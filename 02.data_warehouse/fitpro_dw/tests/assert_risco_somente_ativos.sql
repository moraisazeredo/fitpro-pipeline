-- R8: nenhum aluno cancelado até a data de referência (ou matriculado depois dela) pode estar na lista
-- de risco, e nenhum aluno com check-in nos últimos 21 dias. Zero linhas = passou.

{% set data_ref = "'" ~ var('data_referencia') ~ "'::date" %}

select
    r.id_aluno,
    a.data_matricula,
    a.data_cancelamento,
    r.ultimo_checkin,
    r.dias_sem_treino
from {{ ref('cons_alunos_risco') }} r
join {{ ref('stg_aluno') }} a
    on a.id_aluno = r.id_aluno
where a.data_matricula > {{ data_ref }}
   or a.data_cancelamento < {{ data_ref }}
   or exists (
        select 1
        from {{ ref('stg_checkins') }} c
        where c.id_aluno = r.id_aluno
          and c.data > {{ data_ref }} - 21
          and c.data <= {{ data_ref }}
   )
