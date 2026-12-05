-- R3 + R4: receita e inadimplência mensal por unidade.
-- Grão: competência × unidade (12 × 12 = 144 linhas, garantidas pelo cross join meses × unidades).
--
-- Regras:
--   * unidade = id_unidade_origem do aluno (regra do slide);
--   * a receita entra pela COMPETÊNCIA (mês de referência da mensalidade), não pela data_pagamento;
--   * emitidas = mensalidades do mês exceto Estornado;
--   * receita_recebida = soma do valor com status Pago ou Pago em atraso (inclui multa e juros);
--   * valor_em_aberto = soma do valor com status Em aberto;
--   * pct_inadimplencia = qtd Em aberto ÷ qtd emitidas × 100 (% de mensalidades, não de valor).

with meses as (
    select competencia from {{ ref('int_meses_2025') }}
),

unidades as (
    select id_unidade, nome_unidade from {{ ref('stg_unidade') }}
),

pagamentos as (
    select
        competencia,
        id_unidade_origem                                         as id_unidade,
        count(*) filter (where fl_emitida)                        as qtd_mensalidades,
        count(*) filter (where fl_em_aberto)                      as qtd_em_aberto,
        sum(valor) filter (where fl_recebida)                     as receita_recebida,
        sum(valor) filter (where fl_em_aberto)                    as valor_em_aberto
    from {{ ref('int_pagamentos_validados') }}
    group by 1, 2
)

select
    m.competencia::text                                                           as competencia,
    u.id_unidade::integer                                                         as id_unidade,
    u.nome_unidade::text                                                          as nome_unidade,
    coalesce(p.qtd_mensalidades, 0)::integer                                      as qtd_mensalidades,
    coalesce(p.qtd_em_aberto, 0)::integer                                         as qtd_em_aberto,
    coalesce(p.receita_recebida, 0)::numeric(12,2)                                as receita_recebida,
    coalesce(p.valor_em_aberto, 0)::numeric(12,2)                                 as valor_em_aberto,
    coalesce(round(100.0 * p.qtd_em_aberto / nullif(p.qtd_mensalidades, 0), 2), 0)::numeric(5,2)
                                                                                  as pct_inadimplencia
from meses m
cross join unidades u
left join pagamentos p
    on p.competencia = m.competencia
   and p.id_unidade = u.id_unidade
