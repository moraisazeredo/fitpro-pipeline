-- R8: alunos em risco = ativos em var('data_referencia') (2025-12-31) sem check-in nos últimos 21 dias.
-- Grão: 1 linha por aluno em risco.
--
-- Regras:
--   * "ativo" = mesma definição da Etapa 9.1 (macro aluno_ativo_em), na data de referência;
--   * ultimo_checkin = check-in mais recente até a data de referência; nulo se o aluno nunca treinou;
--   * dias_sem_treino = data_referencia - ultimo_checkin;
--   * entra quem tem dias_sem_treino > 21 (exatamente 21 dias NÃO entra) ou nunca treinou
--     (ultimo_checkin nulo: o slide diz que pode ser nulo, então o aluno precisa aparecer);
--   * plano e unidade = nomes do plano atual e da unidade de origem (unidade pode ser nula);
--   * usa var('data_referencia'), nunca current_date: o resultado é reproduzível.

{% set data_ref = "'" ~ var('data_referencia') ~ "'::date" %}

with alunos as (
    select * from {{ ref('int_alunos_contrato') }}
),

ultimo as (
    select
        id_aluno,
        max(data) as ultimo_checkin
    from {{ ref('int_checkins') }}
    where data <= {{ data_ref }}
    group by 1
)

select
    a.id_aluno::integer                                        as id_aluno,
    a.nome_aluno::text                                         as nome_aluno,
    a.nome_plano::text                                         as nome_plano,
    a.nome_unidade_origem::text                                as nome_unidade,
    u.ultimo_checkin::date                                     as ultimo_checkin,
    ({{ data_ref }} - u.ultimo_checkin)::integer                as dias_sem_treino
from alunos a
left join ultimo u
    on u.id_aluno = a.id_aluno
where {{ aluno_ativo_em(data_ref, alias='a') }}
  and (u.ultimo_checkin is null or {{ data_ref }} - u.ultimo_checkin > 21)
