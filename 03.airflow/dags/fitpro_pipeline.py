"""
FitPro: carga da raw -> dbt (staging, qualidade, intermediate, consumo + testes) -> export CSV.

Decisões (documentadas no README):
- schedule=None: os dados são estáticos (um extrato de 2025). Rodar todo dia só repetiria o mesmo
  resultado; a DAG é disparada manualmente quando chegar um extrato novo.
- Retries: só nas tasks que falam com o banco (carga e export), onde uma falha costuma ser transitória
  (conexão). validar_arquivos não tem retry: arquivo faltando não se resolve sozinho.
- Teste dbt com severidade error falhando PARA o pipeline: com o Cosmos a task de teste falha e o export
  não roda, então nenhum CSV é gerado a partir de dados reprovados. Testes warn só reportam.
"""

import sys
from datetime import datetime, timedelta
from pathlib import Path

from airflow.providers.postgres.hooks.postgres import PostgresHook
from airflow.sdk import dag, task
from cosmos import DbtTaskGroup, ExecutionConfig, ProfileConfig, ProjectConfig
from cosmos.profiles import PostgresUserPasswordProfileMapping

AIRFLOW_HOME = Path("/usr/local/airflow")
DBT_PROJECT = AIRFLOW_HOME / "dbt" / "fitpro_dw"
DATA_DIR = AIRFLOW_HOME / "include" / "data"
SQL_DIR = AIRFLOW_HOME / "include" / "sql"
EXPORT_DIR = AIRFLOW_HOME / "include" / "exports"
CONN_ID = "fitpro_postgres"

# tabela da raw = nome do arquivo CSV (sem extensão)
TABELAS = [
    "dim_unidade",
    "dim_plano",
    "dim_aluno",
    "dim_calendario",
    "fato_checkins",
    "fato_pagamentos",
]

# tabela de consumo -> ordenação do CSV exportado
SCHEMA_CONSUMO = "public_consumo"
CONSUMO = {
    "cons_receita_mensal": "competencia, id_unidade",
    "cons_retencao_mensal": "competencia, id_plano",
    "cons_ocupacao": "id_unidade, dia_semana_num, hora",
    "cons_alunos_risco": "id_aluno",
}

profile_config = ProfileConfig(
    profile_name="fitpro_dw",
    target_name="dev",
    profile_mapping=PostgresUserPasswordProfileMapping(
        conn_id=CONN_ID,
        profile_args={"schema": "public"},
    ),
)


# O provider Postgres do Airflow 3 pode usar psycopg 3 (cursor.copy) ou psycopg2 (cursor.copy_expert).
# Estes dois helpers funcionam com qualquer um dos drivers.
def copiar_arquivo_para_tabela(cur, sql: str, caminho: str) -> None:
    if hasattr(cur, "copy_expert"):  # psycopg2
        with open(caminho, encoding="utf-8") as f:
            cur.copy_expert(sql, f)
    else:  # psycopg 3
        with open(caminho, "rb") as f, cur.copy(sql) as copy:
            while bloco := f.read(1024 * 1024):
                copy.write(bloco)


def copiar_consulta_para_arquivo(cur, sql: str, caminho: Path) -> None:
    if hasattr(cur, "copy_expert"):  # psycopg2
        with caminho.open("w", encoding="utf-8", newline="") as f:
            cur.copy_expert(sql, f)
    else:  # psycopg 3
        with caminho.open("wb") as f, cur.copy(sql) as copy:
            for bloco in copy:
                f.write(bloco)


@dag(
    schedule=None,
    start_date=datetime(2025, 1, 1),
    catchup=False,
    tags=["fitpro"],
    doc_md=__doc__,
)
def fitpro_pipeline():

    @task(retries=0)
    def validar_arquivos() -> list[str]:
        """Confere se cada CSV existe e tem cabeçalho + pelo menos 1 linha de dados."""
        problemas = []
        arquivos = []
        for tabela in TABELAS:
            caminho = DATA_DIR / f"{tabela}.csv"
            if not caminho.is_file():
                problemas.append(f"{caminho}: arquivo não encontrado")
                continue
            with caminho.open(encoding="utf-8") as f:
                linhas = sum(1 for _ in f)
            if linhas < 2:
                problemas.append(f"{caminho}: sem linhas de dados ({linhas} linha(s))")
                continue
            print(f"{tabela}: {linhas - 1} linhas de dados")
            arquivos.append(str(caminho))
        if problemas:
            raise FileNotFoundError("Arquivos de entrada inválidos:\n" + "\n".join(problemas))
        return arquivos

    @task(retries=2, retry_delay=timedelta(seconds=30))
    def carregar_raw(arquivos: list[str]) -> dict:
        """Cria a raw (raw_ddl.sql) e faz TRUNCATE + COPY de cada tabela numa única transação.

        TRUNCATE + COPY deixa a carga idempotente: rodar duas vezes dá as mesmas contagens.
        """
        hook = PostgresHook(postgres_conn_id=CONN_ID)
        ddl = (SQL_DIR / "raw_ddl.sql").read_text(encoding="utf-8")
        contagens = {}
        conn = hook.get_conn()
        try:
            with conn.cursor() as cur:
                cur.execute(ddl)
                for caminho in arquivos:
                    tabela = Path(caminho).stem
                    cur.execute(f"TRUNCATE raw.{tabela};")
                    copiar_arquivo_para_tabela(
                        cur, f"COPY raw.{tabela} FROM STDIN WITH (FORMAT csv, HEADER true)", caminho
                    )
                    cur.execute(f"SELECT count(*) FROM raw.{tabela};")
                    contagens[tabela] = cur.fetchone()[0]
                    print(f"raw.{tabela}: {contagens[tabela]} linhas")
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()
        return contagens

    if DBT_PROJECT.exists() or "pytest" not in sys.modules:
        dbt = DbtTaskGroup(
            group_id="dbt_fitpro",
            project_config=ProjectConfig(DBT_PROJECT),
            profile_config=profile_config,
            execution_config=ExecutionConfig(
                dbt_executable_path=str(AIRFLOW_HOME / "dbt_venv" / "bin" / "dbt"),
            ),
            operator_args={"install_deps": True},
            default_args={"retries": 0},
        )
    else:
        # `astro dev parse` roda num container de teste sem os volumes do docker-compose.override.yml,
        # então o projeto dbt não existe lá. Só nesse caso (pytest) o grupo vira um placeholder, para o
        # teste de integridade conferir o resto da DAG. Em execução real, a falta do projeto continua
        # sendo um erro do Cosmos.
        from airflow.providers.standard.operators.empty import EmptyOperator

        dbt = EmptyOperator(task_id="dbt_fitpro_placeholder")

    @task(retries=2, retry_delay=timedelta(seconds=30))
    def exportar_consumo() -> list[str]:
        """Exporta cada tabela de consumo para include/exports (= pasta exports/ do repositório)."""
        hook = PostgresHook(postgres_conn_id=CONN_ID)
        EXPORT_DIR.mkdir(parents=True, exist_ok=True)
        gerados = []
        conn = hook.get_conn()
        try:
            with conn.cursor() as cur:
                for tabela, ordem in CONSUMO.items():
                    destino = EXPORT_DIR / f"{tabela}.csv"
                    sql = (
                        f"COPY (SELECT * FROM {SCHEMA_CONSUMO}.{tabela} ORDER BY {ordem}) "
                        "TO STDOUT WITH (FORMAT csv, HEADER true)"
                    )
                    copiar_consulta_para_arquivo(cur, sql, destino)
                    with destino.open(encoding="utf-8") as f:
                        linhas = sum(1 for _ in f) - 1
                    print(f"{destino.name}: {linhas} linhas")
                    gerados.append(str(destino))
        finally:
            conn.close()
        return gerados

    carregar_raw(validar_arquivos()) >> dbt >> exportar_consumo()


fitpro_pipeline()
