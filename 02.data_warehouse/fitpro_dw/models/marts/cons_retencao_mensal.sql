-- R5 + R6: frequência e churn mensal por plano.
-- Grão: competência × plano (12 × 5 = 60 linhas, garantidas pelo cross join meses × planos).
--
-- Regras:
--   * ativos_inicio_mes = alunos ativos no dia 1 do mês (macro aluno_ativo_em);
--   * cancelamentos = alunos com data_cancelamento dentro do mês;
--   * churn_pct = cancelamentos ÷ ativos_inicio_mes × 100 (regra do slide);
--   * freq_media_aluno = check-ins do mês ÷ alunos ativos em ALGUM dia do mês (ativos_no_mes).
--     Usar só os ativos do dia 1 inflaria a frequência: quem se matricula no meio do mês treina,
--     mas não estaria no denominador. ativos_no_mes = quantidade de mensalidades emitidas no mês;
--   * plano = plano atual do aluno (premissa: sem troca de plano no ano).

with meses as (
    select competencia from {{ ref('int_meses_2025') }}
),

planos as (
    select id_plano, nome_plano from {{ ref('stg_plano') }}
),

alunos_mes as (
    select
        competencia,
        id_plano,
        count(*) filter (where fl_ativo_inicio_mes)    as ativos_inicio_mes,
        count(*)                                       as ativos_no_mes,
        count(*) filter (where fl_cancelou_no_mes)     as cancelamentos,
        sum(qtd_checkins)                              as qtd_checkins
    from {{ ref('int_alunos_mes') }}
    group by 1, 2
)

select
    m.competencia::text                                                                as competencia,
    p.id_plano::integer                                                                as id_plano,
    p.nome_plano::text                                                                 as nome_plano,
    coalesce(a.ativos_inicio_mes, 0)::integer                                          as ativos_inicio_mes,
    coalesce(a.cancelamentos, 0)::integer                                              as cancelamentos,
    coalesce(round(100.0 * a.cancelamentos / nullif(a.ativos_inicio_mes, 0), 2), 0)::numeric(5,2)
                                                                                       as churn_pct,
    coalesce(a.ativos_no_mes, 0)::integer                                              as ativos_no_mes,
    coalesce(a.qtd_checkins, 0)::integer                                               as qtd_checkins,
    coalesce(round(1.0 * a.qtd_checkins / nullif(a.ativos_no_mes, 0), 2), 0)::numeric(6,2)
                                                                                       as freq_media_aluno
from meses m
cross join planos p
left join alunos_mes a
    on a.competencia = m.competencia
   and a.id_plano = p.id_plano
