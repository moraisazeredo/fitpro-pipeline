-- 1 linha por aluno: aluno + plano + unidade de origem + flags de contrato.
-- Premissa: id_plano da dim_aluno é o plano atual e vale para todo o período (sem troca de plano).

with alunos as (
    select * from {{ ref('stg_aluno') }}
),

planos as (
    select * from {{ ref('stg_plano') }}
),

unidades as (
    select * from {{ ref('stg_unidade') }}
)

select
    a.id_aluno,
    a.nome_aluno,
    a.sexo,
    a.data_nascimento,
    a.bairro,
    a.objetivo,
    a.data_matricula,
    a.data_cancelamento,
    a.status,
    a.id_plano,
    p.nome_plano,
    p.valor_mensal,
    p.acesso_todas_unidades,
    a.id_unidade_origem,
    u.nome_unidade                                                       as nome_unidade_origem,
    {{ aluno_ativo_em("'" ~ var('data_referencia') ~ "'::date", alias='a') }} as fl_ativo_data_referencia,
    a.data_cancelamento between date '2025-01-01' and date '2025-12-31'  as fl_cancelou_2025
from alunos a
left join planos p
    on p.id_plano = a.id_plano
left join unidades u
    on u.id_unidade = a.id_unidade_origem
