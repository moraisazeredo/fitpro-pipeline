# FitPro · Camada de consumo e painel de retenção

![CI](https://github.com/moraisazeredo/fitpro-pipeline/actions/workflows/ci.yml/badge.svg)

Pipeline de dados da **FitPro**, uma rede com 12 academias. O DW de entrada já vem em modelo estrela
(4 dimensões e 2 fatos, ~660 mil linhas de 2025). Este projeto prova que dá para confiar nesses dados,
calcula os indicadores de receita, inadimplência, retenção, ocupação e risco, publica tudo numa camada
de consumo e mostra o resultado num painel de 1 página para a diretoria.

![Painel](docs/painel.png)

## Sumário

1. [Contexto e objetivo](#1-contexto-e-objetivo)
2. [Arquitetura e stack](#2-arquitetura-e-stack)
3. [Como rodar do zero](#3-como-rodar-do-zero)
4. [Estrutura do repositório](#4-estrutura-do-repositório)
5. [Modelagem](#5-modelagem)
6. [Qualidade de dados](#6-qualidade-de-dados)
7. [Requisitos R1 a R9](#7-requisitos-r1-a-r9)
8. [Decisões e premissas](#8-decisões-e-premissas)
9. [Painel](#9-painel)
10. [Limitações e próximos passos](#10-limitações-e-próximos-passos)

---

## 1. Contexto e objetivo

| Tabela | Linhas | Papel |
|---|---:|---|
| dim_unidade | 12 | academias |
| dim_plano | 5 | planos de assinatura |
| dim_aluno | 12.000 | alunos e contrato |
| dim_calendario | 365 | dias de 2025 |
| fato_checkins | 548.273 | 1 linha por entrada na academia |
| fato_pagamentos | 102.352 | 1 linha por mensalidade |

**Objetivo:** carregar as 6 tabelas com tipos corretos, validar chaves e coerência, e entregar 4 tabelas
de consumo (`cons_receita_mensal`, `cons_retencao_mensal`, `cons_ocupacao`, `cons_alunos_risco`),
exportadas em CSV, com um painel de 1 página.

## 2. Arquitetura e stack

```mermaid
flowchart LR
    CSV["data/*.csv<br/>6 arquivos"] -->|validar_arquivos| V{ok?}
    V -->|carregar_raw<br/>TRUNCATE + COPY| RAW[("raw")]
    RAW --> STG[("public_staging<br/>tipos + contratos")]
    STG --> DQ[("public_dq<br/>relatório de qualidade")]
    STG --> INT[("public_intermediate<br/>regras e flags")]
    INT --> CONS[("public_consumo<br/>4 tabelas cons_*")]
    CONS -->|exportar_consumo| EXP["exports/*.csv"]
    CONS --> PAINEL["Painel Streamlit"]
    subgraph Airflow ["Airflow (Astro CLI) · DAG fitpro_pipeline"]
        V
        DBT["dbt via Cosmos<br/>1 task por modelo e teste"]
    end
    RAW -.-> DBT -.-> CONS
```

| Peça | Por que, para este volume |
|---|---|
| **PostgreSQL 17** (Docker, porta 5433) | ~660 mil linhas cabem com folga num Postgres local. SQL padrão, `COPY` rápido, roda igual na máquina e no CI. Um warehouse em nuvem seria custo e complexidade sem ganho. |
| **dbt** (core 1.12 + postgres) | Transformações em SQL versionado, testes e contratos declarativos, linhagem e documentação automáticas. |
| **Airflow** (Astro CLI, Runtime 3.4) + **Cosmos** | Orquestra carga → dbt → export com retries e logs. O Cosmos transforma cada modelo e teste do dbt numa task. |
| **Docker** | Banco e Airflow reproduzíveis do zero com um comando. |
| **uv** (Python 3.12) | Ambiente Python fixo (`uv.lock`), sem depender do Python global. |
| **Streamlit** + Plotly | Painel em código versionado, sobe com um comando e lê só a camada de consumo. |
| **GitHub Actions** | A cada push ou PR no `main`, sobe um Postgres 17 vazio, cria e carrega a raw, roda `dbt build` e publica o `target/` como artifact `dbt-target`. Prova automática de que o projeto roda do zero. |

## 3. Como rodar do zero

Pré-requisitos (Windows, PowerShell): Docker Desktop, Git, uv e Astro CLI.

```powershell
winget install -e --id Docker.DockerDesktop
winget install -e --id Git.Git
winget install -e --id astral-sh.uv
winget install -e --id Astronomer.Astro
```

```powershell
git clone https://github.com/moraisazeredo/fitpro-pipeline.git C:\dev\fitpro-pipeline

# 1. banco (Postgres 17 na porta 5433)
cd C:\dev\fitpro-pipeline\01.local_setup
Copy-Item .env.example .env          # edite a senha no .env
docker compose up -d
uv sync                              # ambiente Python 3.12 com dbt, streamlit etc.

# 2. Airflow: carga + dbt + export (Postgres interno do Airflow na 5435, UI na 8080)
cd ..\03.airflow
Copy-Item .env.example .env          # use a MESMA senha do 01.local_setup\.env
astro dev start
astro dev run dags test fitpro_pipeline

# 3. painel (http://localhost:8501)
cd ..
uv run --project 01.local_setup streamlit run dashboard/app.py

# desligar tudo
cd 03.airflow ; astro dev stop
cd ..\01.local_setup ; docker compose down -v
```

O passo 2 carrega a raw, roda todos os modelos e testes do dbt e grava os 4 CSVs em `exports/`.
A DAG também pode ser disparada pela interface: http://localhost:8080 → `fitpro_pipeline` → Trigger.

<details>
<summary>Rodar o dbt sem o Airflow (desenvolvimento)</summary>

```powershell
cd C:\dev\fitpro-pipeline
.\01.local_setup\.venv\Scripts\Activate.ps1
$env:DBT_USER = "fitpro"
$env:DBT_PASSWORD = "<a senha do .env>"

# carga manual da raw (o Airflow faz isso na task carregar_raw)
Get-Content sql\raw_ddl.sql | docker exec -i fitpro_postgres psql -U fitpro -d fitpro_dw -v ON_ERROR_STOP=1
foreach ($t in "dim_unidade","dim_plano","dim_aluno","dim_calendario","fato_checkins","fato_pagamentos") {
  docker exec fitpro_postgres psql -U fitpro -d fitpro_dw -c "TRUNCATE raw.$t; COPY raw.$t FROM '/data/$t.csv' WITH (FORMAT csv, HEADER true);"
}

cd 02.data_warehouse\fitpro_dw
dbt deps
dbt build                          # todos os modelos + testes, na ordem
dbt docs generate
dbt docs serve --port 8081         # 8080 é do Airflow

# relatório de qualidade em Markdown
cd ..\..
uv run --project 01.local_setup python docs/gerar_relatorio_qualidade.py
```
</details>

## 4. Estrutura do repositório

```text
fitpro-pipeline/
├── .github/workflows/ci.yml        # CI: dbt build num Postgres descartável
├── 01.local_setup/                 # docker-compose do Postgres, .env.example, ambiente uv (pyproject, uv.lock)
├── 02.data_warehouse/fitpro_dw/    # projeto dbt
│   ├── macros/aluno_ativo_em.sql   # conceito central "aluno ativo em D"
│   ├── models/staging/             # 6 stg_* (tipos, contratos)
│   ├── models/quality/             # 5 dq_* (relatório de qualidade)
│   ├── models/intermediate/        # 6 int_* (regras, flags, base da ocupação)
│   ├── models/marts/               # 4 cons_* (camada de consumo)
│   └── tests/                      # testes singulares (coerência e reconciliação)
├── 03.airflow/                     # projeto Astro: Dockerfile, DAG, docker-compose.override.yml
├── sql/raw_ddl.sql                 # DDL da raw (usado pelo Airflow e pelo CI)
├── data/                           # os 6 CSVs de entrada
├── exports/                        # CSVs da camada de consumo (gerados pela DAG)
├── dashboard/app.py                # painel Streamlit (R9)
└── docs/                           # decisões, relatório de qualidade, prints
```

## 5. Modelagem

| Camada | Schema | Materialização | Modelos | Grão |
|---|---|---|---|---|
| raw | `raw` | tabela (COPY) | 6 tabelas, cópia fiel dos CSVs | igual ao CSV |
| staging | `public_staging` | view | `stg_unidade`, `stg_plano`, `stg_aluno`, `stg_calendario`, `stg_checkins`, `stg_pagamentos` | 1 por linha da raw |
| qualidade | `public_dq` | tabela | `dq_unicidade_chaves`, `dq_chaves_repetidas`, `dq_integridade_referencial`, `dq_coerencia`, `dq_reconciliacao_camadas` | regra / chave / relação |
| intermediate | `public_intermediate` | tabela | `int_alunos_contrato` (aluno), `int_meses_2025` (mês), `int_alunos_mes` (aluno × mês), `int_checkins` (check-in), `int_checkins_por_hora` (check-in × hora), `int_pagamentos_validados` (pagamento) | ver nome |
| consumo | `public_consumo` | tabela | `cons_receita_mensal` (competência × unidade, 144), `cons_retencao_mensal` (competência × plano, 60), `cons_ocupacao` (unidade × dia × hora, 2.016), `cons_alunos_risco` (aluno em risco, 1.114) | ver nome |

Os schemas levam o prefixo `public_` do target do dbt (decisão D4).

**Linhagem (dbt docs):**

![Linhagem](docs/linhagem.png)

## 6. Qualidade de dados

Relatório completo com os números: [docs/relatorio_qualidade.md](docs/relatorio_qualidade.md)
(gerado a partir dos modelos `dq_*`).

| # | Validação do slide | Encontrado | Ação tomada |
|---|---|---:|---|
| 1 | Tipos de data e decimal | 6 tabelas | Convertidos na staging (`date`, `numeric(10,2)`, `time`, `integer`) e provados por contratos do dbt |
| 2 | Check-in sem saída | 16.419 (2,99%) | Mantidos e sinalizados (`fl_sem_saida`); duração padrão de 70 min (mediana) na ocupação. D7 |
| 2 | Treino que atravessa a meia-noite | 1.401 (0,26%) | Não é erro: duração soma 24h. D8 |
| 3 | Aluno ativo = `data_cancelamento` nula | 0 incoerências | Regra "ativo" derivada das datas (macro `aluno_ativo_em`). D10 |
| 4 | Unicidade das chaves | 0 repetidas, 0 nulas (6 chaves) | Testes `unique` + `not_null` (error) |
| 5 | Integridade referencial | 0 órfãos (6 relações) | Testes `relationships` (warn) + `dq_integridade_referencial` |
| 6 | Check-in antes da matrícula / depois do cancelamento | 0 / 0 | Teste singular `assert_checkin_dentro_do_contrato` (warn) |
| 7 | Status Pago sem `data_pagamento` | 0 | Teste singular `assert_pago_com_data_pagamento` (warn) |

**Reconciliação entre camadas:** raw = staging nas 6 tabelas; raw = staging = intermediate nos check-ins
(548.273); receita, valor em aberto e mensalidades do consumo = staging filtrada
(`assert_receita_reconcilia`); cancelamentos do ano = staging (`assert_cancelamentos_reconcilia`);
horas-aluno da ocupação = duração dos check-ins (`assert_ocupacao_reconcilia`).

**Testes:** `dbt build` com **144 itens verdes** (21 modelos e 123 testes), nenhum `warn` disparado,
rodando na máquina, na DAG do Airflow e no CI ([.github/workflows/ci.yml](.github/workflows/ci.yml)).
Severidade: `error` para PK, domínio, faixas, contratos e reconciliações; `warn` para FK e validações 3, 6 e 7 (D6).

## 7. Requisitos R1 a R9

| Req | Onde está | Evidência |
|---|---|---|
| R1 · 6 tabelas com tipos corretos | `sql/raw_ddl.sql`, `models/staging/` | contratos do dbt nos 6 `stg_*`; `equal_rowcount` raw = staging; consulta em `information_schema.columns`; CI carregando do zero a cada PR |
| R2 · unicidade, integridade, relatório | `models/staging/staging.yml`, `tests/`, `models/quality/` | [docs/relatorio_qualidade.md](docs/relatorio_qualidade.md) |
| R3 · receita mensal por unidade | `models/marts/cons_receita_mensal.sql` | 144 linhas (`expect_table_row_count_to_equal`), `assert_receita_reconcilia`, [exports/cons_receita_mensal.csv](exports/cons_receita_mensal.csv) |
| R4 · inadimplência mensal | `cons_receita_mensal.pct_inadimplencia` | `accepted_range` 0 a 100; mesmo CSV |
| R5 · frequência por plano | `models/marts/cons_retencao_mensal.sql` | 60 linhas, `(competencia, id_plano)` único, [exports/cons_retencao_mensal.csv](exports/cons_retencao_mensal.csv) |
| R6 · churn mensal | `cons_retencao_mensal.churn_pct` | `accepted_range` 0 a 100; `assert_cancelamentos_reconcilia` (1.014 = 1.014) |
| R7 · ocupação vs capacidade | `models/marts/cons_ocupacao.sql`, `int_checkins_por_hora` | 2.016 linhas, `(id_unidade, dia_semana, hora)` único, `pct_ocupacao` ≤ 100, `assert_ocupacao_reconcilia`, [exports/cons_ocupacao.csv](exports/cons_ocupacao.csv) |
| R8 · alunos em risco | `models/marts/cons_alunos_risco.sql` | `id_aluno` único, `dias_sem_treino > 21`, `assert_risco_somente_ativos`, [exports/cons_alunos_risco.csv](exports/cons_alunos_risco.csv) |
| R9 · consumo + CSV + painel | schema `public_consumo`, `exports/`, `dashboard/app.py` | 4 CSVs gerados pela task `exportar_consumo`; [docs/painel.png](docs/painel.png) |

### Evidências da orquestração (Airflow)

DAG `fitpro_pipeline` verde do início ao fim: 44 tasks (`validar_arquivos`, `carregar_raw`, 41 tasks do dbt
geradas pelo Cosmos e `exportar_consumo`), em cerca de 4 min 30 s.

![DAG verde na visão Graph](docs/evidencias/airflow_dag_graph.png)

Contagens da carga gravadas pela task `carregar_raw` (XCom). Rodando a DAG duas vezes seguidas, as contagens
são as mesmas (carga idempotente com `TRUNCATE` + `COPY` numa transação):

![Contagens da carregar_raw](docs/evidencias/airflow_xcom_carregar_raw.png)

## 8. Decisões e premissas

Todas as decisões, com contexto, opções e impacto, estão em [docs/decisoes.md](docs/decisoes.md). Resumo:

- **S/N → boolean** na staging; `competencia` mantida como texto `AAAA-MM` + `competencia_inicio` (data). (D1, D2)
- **Aluno ativo em D:** `data_matricula <= D` e (`data_cancelamento` nula ou `>= D`), numa macro reusada em R5, R6 e R8. (D10)
- **Check-in sem saída:** duração padrão de 70 min (mediana; ausência aleatória, ~3% em todo recorte). (D7)
- **Receita pela competência**, na unidade de origem do aluno; emitidas = sem Estornado; inadimplência por quantidade. (D11)
- **Plano atual** vale para o ano inteiro (premissa: sem troca de plano). (D12)
- **Frequência** = check-ins ÷ alunos ativos em algum dia do mês. (D13)
- **Churn e inadimplência médios** = média simples dos 12 meses (a ponderada dá o mesmo número). (D12, D14)
- **Ocupação** = minutos de presença ÷ 60, média sobre todos os dias da semana de 2025, feriados incluídos, horas vazias = 0. (D15)
- **Risco:** mais de 21 dias sem treino (21 exatos não entra) ou nunca treinou; data fixa `var('data_referencia')`. (D16)
- **Airflow:** `schedule=None` (dados estáticos); retries só em carga e export; teste `error` reprovado para o export. (D17 a D19)

## 9. Painel

`uv run --project 01.local_setup streamlit run dashboard/app.py` → http://localhost:8501

O painel lê **só** o schema `public_consumo` e mostra os 4 números, a receita mensal por unidade
(um mini-gráfico por unidade, na mesma escala) e o mapa de calor de ocupação (Segunda → Domingo, 0h → 23h,
com seletor de unidade). As definições das métricas ficam no rodapé.

| Receita 2025 | Churn médio mensal | Inadimplência média | Alunos em risco |
|---:|---:|---:|---:|
| **R$ 11.174.350,43** | **1,02%** | **6,15%** | **1.114** |

Consulta que confirma os 4 números direto na camada de consumo:

```sql
with receita as (
    select sum(receita_recebida) as receita_2025
    from public_consumo.cons_receita_mensal
),
churn as (
    select avg(churn_mes) as churn_medio
    from (select 100.0 * sum(cancelamentos) / sum(ativos_inicio_mes) as churn_mes
          from public_consumo.cons_retencao_mensal group by competencia) m
),
inadimplencia as (
    select avg(inad_mes) as inadimplencia_media
    from (select 100.0 * sum(qtd_em_aberto) / sum(qtd_mensalidades) as inad_mes
          from public_consumo.cons_receita_mensal group by competencia) m
),
risco as (
    select count(*) as alunos_risco from public_consumo.cons_alunos_risco
)
select * from receita, churn, inadimplencia, risco;
-- receita_2025 = 11174350.43 | churn_medio = 1.02 | inadimplencia_media = 6.15 | alunos_risco = 1114
```

Leituras rápidas: a receita da rede cresce todo mês (R$ 831 mil em janeiro → R$ 1,03 milhão em dezembro),
o churn fica entre 0,91% e 1,21% ao mês, e o pico de ocupação é às 19h, mas sempre abaixo de 14% da capacidade declarada.

## 10. Limitações e próximos passos

- **Troca de plano:** o modelo assume o plano atual para o ano inteiro. Com um histórico de contratos (SCD tipo 2), churn e frequência por plano ficariam exatos.
- **Capacidade declarada:** a ocupação máxima é 13,5%. Vale confirmar se `capacidade_simultanea` é a lotação real ou um limite legal.
- **Duração padrão de 70 min:** com mais dados, a imputação poderia usar a mediana por aluno ou por faixa de horário.
- **Dados estáticos:** com extratos diários, a DAG passaria a `@daily` com carga incremental e testes de *freshness*.
- **Alunos em risco:** priorizar a lista por plano e valor da mensalidade, e acompanhar quantos voltam a treinar.
- **Schemas:** usar a macro `generate_schema_name` para nomes exatos (`staging`, `consumo`) num ambiente compartilhado.
