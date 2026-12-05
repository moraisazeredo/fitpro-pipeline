-- 1 linha por aluno × mês de 2025: ativo no dia 1? ativo em algum dia? cancelou no mês? quantos check-ins?
-- Base de R5 (frequência) e R6 (churn). Só entram pares em que o aluno teve contrato em algum dia do mês.

with alunos as (
    select * from {{ ref('int_alunos_contrato') }}
),

meses as (
    select * from {{ ref('int_meses_2025') }}
),

checkins_mes as (
    select
        id_aluno,
        to_char(data, 'YYYY-MM') as competencia,
        count(*)                 as qtd_checkins
    from {{ ref('int_checkins') }}
    group by 1, 2
)

select
    m.competencia,
    m.inicio_mes,
    a.id_aluno,
    a.id_plano,
    a.nome_plano,
    a.id_unidade_origem,
    {{ aluno_ativo_em('m.inicio_mes', alias='a') }}                        as fl_ativo_inicio_mes,
    coalesce(a.data_cancelamento between m.inicio_mes and m.fim_mes, false) as fl_cancelou_no_mes,
    coalesce(c.qtd_checkins, 0)                                             as qtd_checkins
from meses m
join alunos a
    on {{ aluno_ativo_no_periodo('m.inicio_mes', 'm.fim_mes', alias='a') }}
left join checkins_mes c
    on c.id_aluno = a.id_aluno
   and c.competencia = m.competencia
