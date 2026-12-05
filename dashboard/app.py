"""
Painel de retenção FitPro (R9) - 1 página.

Lê SOMENTE a camada de consumo (schema public_consumo), nunca raw ou staging.
Rodar a partir da raiz do repositório:
    uv run --project 01.local_setup streamlit run dashboard/app.py
"""

import os
from pathlib import Path

import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
import streamlit as st
from dotenv import load_dotenv
from sqlalchemy import create_engine, text

RAIZ = Path(__file__).resolve().parents[1]
load_dotenv(RAIZ / "01.local_setup" / ".env")  # DBT_USER / DBT_PASSWORD, se não estiverem no ambiente

SCHEMA = "public_consumo"
DATA_REFERENCIA = "31/12/2025"
DIAS = ["Segunda", "Terca", "Quarta", "Quinta", "Sexta", "Sabado", "Domingo"]
DIAS_ROTULO = ["Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado", "Domingo"]
MESES_ROTULO = ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"]

# Paleta (skill de dataviz): azul de série única + rampa sequencial azul (claro -> escuro)
AZUL = "#257de0"
RAMPA_AZUL = ["#cce3fd", "#9dc8f7", "#6aabf1", "#338ced", "#2370cd", "#1757ac", "#0e3d7e"]
TEXTO = "#191919"
TEXTO_SEC = "#666666"
GRADE = "#e6e6e6"

# A mesma consulta está no README, para conferir os 4 números direto no banco.
SQL_KPIS = f"""
with receita as (
    select sum(receita_recebida) as receita_2025
    from {SCHEMA}.cons_receita_mensal
),
churn as (
    select avg(churn_mes) as churn_medio
    from (
        select 100.0 * sum(cancelamentos) / sum(ativos_inicio_mes) as churn_mes
        from {SCHEMA}.cons_retencao_mensal
        group by competencia
    ) m
),
inadimplencia as (
    select avg(inad_mes) as inadimplencia_media
    from (
        select 100.0 * sum(qtd_em_aberto) / sum(qtd_mensalidades) as inad_mes
        from {SCHEMA}.cons_receita_mensal
        group by competencia
    ) m
),
risco as (
    select count(*) as alunos_risco
    from {SCHEMA}.cons_alunos_risco
)
select * from receita, churn, inadimplencia, risco
"""


# ---------- formatação brasileira ----------
def brl(valor: float, casas: int = 2) -> str:
    s = f"{valor:,.{casas}f}"
    return "R$ " + s.replace(",", "X").replace(".", ",").replace("X", ".")


def pct(valor: float, casas: int = 1) -> str:
    return f"{valor:.{casas}f}".replace(".", ",") + "%"


def inteiro(valor: float) -> str:
    return f"{int(valor):,}".replace(",", ".")


# ---------- dados ----------
@st.cache_resource
def engine():
    user = os.environ.get("DBT_USER", "fitpro")
    senha = os.environ.get("DBT_PASSWORD", "")
    host = os.environ.get("DBT_HOST", "localhost")
    porta = os.environ.get("DBT_PORT", "5433")
    return create_engine(f"postgresql+psycopg://{user}:{senha}@{host}:{porta}/fitpro_dw")


@st.cache_data(ttl=600)
def consultar(sql: str) -> pd.DataFrame:
    with engine().connect() as conn:
        return pd.read_sql(text(sql), conn)


# ---------- página ----------
st.set_page_config(page_title="FitPro | Painel de retenção 2025", layout="wide")
st.markdown(
    """
    <style>
      .block-container {padding-top: 1.6rem; padding-bottom: 0.6rem; max-width: 1400px;}
      .kpi {border: 1px solid #e6e6e6; border-radius: 8px; padding: 14px 18px; background: #ffffff;}
      .kpi .rotulo {color: #666666; font-size: 0.85rem; margin-bottom: 2px;}
      .kpi .valor {color: #191919; font-size: 2rem; font-weight: 600; line-height: 1.15;}
      .kpi .nota {color: #666666; font-size: 0.78rem; margin-top: 2px;}
      .rodape {color: #666666; font-size: 0.8rem; border-top: 1px solid #e6e6e6; padding-top: 8px; margin-top: 4px;}
      h1 {font-size: 1.7rem !important; margin-bottom: 0 !important;}
      h3 {font-size: 1.05rem !important; margin-bottom: 0.2rem !important;}
    </style>
    """,
    unsafe_allow_html=True,
)

try:
    kpis = consultar(SQL_KPIS).iloc[0]
    receita = consultar(f"select * from {SCHEMA}.cons_receita_mensal order by competencia, id_unidade")
    ocupacao = consultar(f"select * from {SCHEMA}.cons_ocupacao")
except Exception as erro:  # banco desligado ou pipeline ainda não rodou
    st.error(
        "Não foi possível ler a camada de consumo. Confira se o Postgres está no ar "
        "(`docker compose up -d` em 01.local_setup) e se o pipeline já rodou.\n\n"
        f"Detalhe: {erro}"
    )
    st.stop()

st.title("FitPro · Painel de retenção")
st.markdown(
    f"<span style='color:{TEXTO_SEC}'>Rede com 12 academias · Período: jan a dez de 2025 · "
    f"Data de referência: {DATA_REFERENCIA} · Fonte: camada de consumo (dbt)</span>",
    unsafe_allow_html=True,
)

# ---- 4 números ----
c1, c2, c3, c4 = st.columns(4)
cartoes = [
    (c1, "Receita 2025", brl(kpis.receita_2025), "Pago + Pago em atraso, por competência"),
    (c2, "Churn médio mensal", pct(kpis.churn_medio, 2), "Média simples dos 12 meses"),
    (c3, "Inadimplência média", pct(kpis.inadimplencia_media, 2), "Média simples dos 12 meses"),
    (c4, "Alunos em risco", inteiro(kpis.alunos_risco), "Ativos sem check-in há mais de 21 dias"),
]
for col, rotulo, valor, nota in cartoes:
    col.markdown(
        f"<div class='kpi'><div class='rotulo'>{rotulo}</div><div class='valor'>{valor}</div>"
        f"<div class='nota'>{nota}</div></div>",
        unsafe_allow_html=True,
    )

st.write("")
esq, dir_ = st.columns([1.15, 1])

# ---- receita mensal por unidade: small multiples (12 unidades > 8 cores categóricas) ----
with esq:
    st.markdown("### Receita mensal por unidade (R$ mil)")
    st.caption("Um painel por unidade, mesma escala: dá para ver quem cresce ou cai.")
    r = receita.copy()
    r["mes"] = r["competencia"].str[5:7].astype(int).map(lambda m: MESES_ROTULO[m - 1])
    r["receita_mil"] = r["receita_recebida"].astype(float) / 1000
    r["receita_fmt"] = r["receita_recebida"].astype(float).map(brl)
    r["unidade"] = r["nome_unidade"].str.replace("FitPro ", "", regex=False)
    ordem_unidades = (
        r.groupby("unidade")["receita_mil"].sum().sort_values(ascending=False).index.tolist()
    )
    fig_r = px.line(
        r,
        x="mes",
        y="receita_mil",
        facet_col="unidade",
        facet_col_wrap=4,
        facet_row_spacing=0.09,
        facet_col_spacing=0.03,
        category_orders={"unidade": ordem_unidades, "mes": MESES_ROTULO},
        custom_data=["unidade", "competencia", "receita_fmt"],
        height=470,
    )
    fig_r.update_traces(
        line=dict(color=AZUL, width=2),
        hovertemplate="<b>%{customdata[0]}</b><br>%{customdata[1]}<br>Receita: %{customdata[2]}<extra></extra>",
    )
    fig_r.for_each_annotation(lambda a: a.update(text=a.text.split("=")[-1], font=dict(size=12, color=TEXTO)))
    fig_r.update_xaxes(
        title=None, showgrid=False, tickvals=["Jan", "Jul"], tickfont=dict(size=10, color=TEXTO_SEC)
    )
    fig_r.update_yaxes(
        title=None, gridcolor=GRADE, zeroline=False, tickfont=dict(size=10, color=TEXTO_SEC), rangemode="tozero"
    )
    fig_r.update_layout(
        margin=dict(l=10, r=10, t=30, b=10),
        plot_bgcolor="#ffffff",
        paper_bgcolor="#ffffff",
        hovermode="closest",
    )
    st.plotly_chart(fig_r, use_container_width=True, config={"displayModeBar": False})

# ---- mapa de calor de ocupação: dia da semana × hora ----
with dir_:
    st.markdown("### Ocupação média por dia da semana e hora (% da capacidade)")
    unidades = (
        receita[["id_unidade", "nome_unidade"]].drop_duplicates().sort_values("id_unidade")
    )
    opcoes = ["Rede (todas as unidades)"] + unidades["nome_unidade"].tolist()
    escolha = st.selectbox("Unidade", opcoes, label_visibility="collapsed")

    o = ocupacao.copy()
    if escolha != opcoes[0]:
        id_sel = int(unidades.loc[unidades["nome_unidade"] == escolha, "id_unidade"].iloc[0])
        o = o[o["id_unidade"] == id_sel]
    # rede: soma dos alunos simultâneos ÷ soma das capacidades (ocupação ponderada pela capacidade)
    g = o.groupby(["dia_semana", "hora"], as_index=False)[["media_simultaneos", "capacidade"]].sum()
    g["pct"] = 100 * g["media_simultaneos"].astype(float) / g["capacidade"].astype(float)
    matriz = (
        g.pivot(index="dia_semana", columns="hora", values="pct").reindex(index=DIAS, columns=range(24)).fillna(0)
    )
    simult = (
        g.pivot(index="dia_semana", columns="hora", values="media_simultaneos")
        .reindex(index=DIAS, columns=range(24))
        .fillna(0)
        .astype(float)
    )
    fig_o = go.Figure(
        go.Heatmap(
            z=matriz.values,
            x=[f"{h:02d}h" for h in range(24)],
            y=DIAS_ROTULO,
            customdata=simult.values,
            colorscale=[[i / (len(RAMPA_AZUL) - 1), c] for i, c in enumerate(RAMPA_AZUL)],
            zmin=0,
            xgap=2,
            ygap=2,
            colorbar=dict(title=dict(text="% cap.", font=dict(size=11, color=TEXTO_SEC)), ticksuffix="%",
                          thickness=12, tickfont=dict(size=10, color=TEXTO_SEC)),
            hovertemplate="%{y}, %{x}<br>Ocupação: %{z:.1f}%<br>Alunos simultâneos (média): %{customdata:.1f}<extra></extra>",
        )
    )
    fig_o.update_yaxes(autorange="reversed", tickfont=dict(size=11, color=TEXTO))
    fig_o.update_xaxes(tickvals=[f"{h:02d}h" for h in range(0, 24, 2)], tickfont=dict(size=10, color=TEXTO_SEC))
    fig_o.update_layout(
        height=420, margin=dict(l=10, r=10, t=10, b=10), plot_bgcolor="#ffffff", paper_bgcolor="#ffffff"
    )
    st.plotly_chart(fig_o, use_container_width=True, config={"displayModeBar": False})
    pico = g.loc[g["pct"].idxmax()]
    st.caption(
        f"Pico: {DIAS_ROTULO[DIAS.index(pico.dia_semana)]} às {int(pico.hora):02d}h, "
        f"{pct(pico.pct)} da capacidade ({str(round(float(pico.media_simultaneos), 1)).replace('.', ',')} alunos em média)."
    )

with st.expander("Ver os dados das tabelas de consumo"):
    t1, t2 = st.tabs(["Receita por unidade", "Ocupação"])
    t1.dataframe(receita, use_container_width=True, hide_index=True)
    t2.dataframe(ocupacao, use_container_width=True, hide_index=True)

st.markdown(
    "<div class='rodape'>"
    "<b>Churn mensal</b> = cancelamentos no mês ÷ alunos ativos no 1º dia do mês × 100 (o painel mostra a média simples dos 12 meses). "
    "<b>Inadimplência</b> = mensalidades Em aberto ÷ mensalidades emitidas (sem Estornado) × 100, média simples dos 12 meses. "
    "<b>Receita</b> = valor das mensalidades Pago e Pago em atraso, pela competência, na unidade de origem do aluno. "
    "<b>Aluno em risco</b> = ativo em 31/12/2025 sem check-in nos últimos 21 dias (inclui quem nunca treinou). "
    "<b>Ocupação</b> = média de alunos dentro da unidade em cada hora (minutos de presença ÷ 60) ÷ capacidade simultânea; "
    "check-in sem saída usa duração padrão de 70 min."
    "</div>",
    unsafe_allow_html=True,
)
