"""
Gera docs/relatorio_qualidade.md a partir dos modelos de qualidade (schema public_dq).

Rodar a partir da raiz do repositório, com o banco no ar e o pipeline já executado:
    uv run --project 01.local_setup python docs/gerar_relatorio_qualidade.py
"""

import os
from datetime import date
from pathlib import Path

import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine, text

RAIZ = Path(__file__).resolve().parents[1]
load_dotenv(RAIZ / "01.local_setup" / ".env")

engine = create_engine(
    "postgresql+psycopg://{u}:{p}@{h}:{porta}/fitpro_dw".format(
        u=os.environ.get("DBT_USER", "fitpro"),
        p=os.environ.get("DBT_PASSWORD", ""),
        h=os.environ.get("DBT_HOST", "localhost"),
        porta=os.environ.get("DBT_PORT", "5433"),
    )
)

SECOES = [
    (
        "Validação 4: unicidade das chaves primárias",
        "select tabela, chave, qtd_linhas, qtd_distintos, qtd_nulos, qtd_repetidos "
        "from public_dq.dq_unicidade_chaves order by tabela",
        "Chaves repetidas listadas uma a uma ficam em `public_dq.dq_chaves_repetidas`.",
    ),
    (
        "Validação 5: integridade referencial",
        "select relacao, qtd_linhas, qtd_nulos, qtd_orfaos "
        "from public_dq.dq_integridade_referencial order by relacao",
        None,
    ),
    (
        "Validações 2, 3, 6 e 7: coerência",
        "select validacao, regra, tabela, qtd_violacoes, qtd_base, pct, acao_tomada "
        "from public_dq.dq_coerencia order by ordem",
        None,
    ),
    (
        "Reconciliação entre camadas",
        "select tabela, linhas_raw, linhas_staging, linhas_intermediate, diferenca, status "
        "from public_dq.dq_reconciliacao_camadas order by tabela",
        None,
    ),
]


def para_markdown(df: pd.DataFrame) -> str:
    df = df.astype(object).where(df.notna(), "")
    cab = "| " + " | ".join(df.columns) + " |"
    sep = "|" + "|".join("---" for _ in df.columns) + "|"
    linhas = ["| " + " | ".join(str(v) for v in linha) + " |" for linha in df.itertuples(index=False)]
    return "\n".join([cab, sep, *linhas])


partes = [
    "# Relatório de qualidade de dados (R2)",
    "",
    f"Gerado em {date.today():%d/%m/%Y} por `docs/gerar_relatorio_qualidade.py` a partir do schema "
    "`public_dq` (modelos `models/quality/`). Quantidade zero também aparece.",
    "",
]
with engine.connect() as conn:
    for titulo, sql, nota in SECOES:
        partes += [f"## {titulo}", "", para_markdown(pd.read_sql(text(sql), conn)), ""]
        if nota:
            partes += [nota, ""]

destino = RAIZ / "docs" / "relatorio_qualidade.md"
destino.write_text("\n".join(partes), encoding="utf-8")
print(f"ok: {destino}")
