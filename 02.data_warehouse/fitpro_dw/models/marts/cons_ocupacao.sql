-- R7: ocupação média por unidade, dia da semana e hora versus a capacidade.
-- Grão: unidade × dia da semana × hora (12 × 7 × 24 = 2.016 linhas; horas sem movimento aparecem com 0).
--
-- Regras:
--   * alunos dentro na hora = minutos de presença na hora ÷ 60 (int_checkins_por_hora);
--   * media_simultaneos = soma dos alunos-hora ÷ número de vezes que aquele dia da semana ocorreu em 2025
--     (contando dias sem movimento). Dividir só pelos dias com check-in superestimaria a ocupação;
--   * feriados entram na média: são dias reais de funcionamento e têm check-ins (25.826 no ano);
--   * dia da semana vem da dim_calendario; dia_semana_num (1 = Segunda ... 7 = Domingo) só para ordenar;
--   * pct_ocupacao = media_simultaneos ÷ capacidade_simultanea × 100.

with calendario as (
    select
        data,
        dia_semana,
        extract(isodow from data)::integer as dia_semana_num
    from {{ ref('stg_calendario') }}
),

dias_semana as (
    select
        dia_semana,
        dia_semana_num,
        count(*) as qtd_dias_no_ano
    from calendario
    group by 1, 2
),

horas as (
    select generate_series(0, 23) as hora
),

unidades as (
    select id_unidade, capacidade_simultanea from {{ ref('stg_unidade') }}
),

presenca as (
    select
        p.id_unidade,
        c.dia_semana,
        p.hora,
        sum(p.minutos_na_hora) / 60.0 as alunos_hora
    from {{ ref('int_checkins_por_hora') }} p
    join calendario c
        on c.data = p.data
    group by 1, 2, 3
),

grade as (
    select
        u.id_unidade,
        u.capacidade_simultanea,
        d.dia_semana,
        d.dia_semana_num,
        d.qtd_dias_no_ano,
        h.hora
    from unidades u
    cross join dias_semana d
    cross join horas h
)

select
    g.id_unidade::integer                                                       as id_unidade,
    g.dia_semana::text                                                          as dia_semana,
    g.dia_semana_num::integer                                                   as dia_semana_num,
    g.hora::integer                                                             as hora,
    round(coalesce(p.alunos_hora, 0) / g.qtd_dias_no_ano, 1)::numeric(8,1)      as media_simultaneos,
    g.capacidade_simultanea::integer                                            as capacidade,
    round(100.0 * coalesce(p.alunos_hora, 0) / g.qtd_dias_no_ano
          / nullif(g.capacidade_simultanea, 0), 1)::numeric(5,1)                as pct_ocupacao
from grade g
left join presenca p
    on p.id_unidade = g.id_unidade
   and p.dia_semana = g.dia_semana
   and p.hora = g.hora
