-- Validação 6: coerência temporal do check-in.
-- Retorna os check-ins feitos antes da matrícula ou depois do cancelamento do aluno.
-- Zero linhas = passou. Severidade warn: o slide pede "validar e reportar; não apagar sem registrar".
{{ config(severity='warn') }}

select
    c.id_checkin,
    c.id_aluno,
    c.data              as data_checkin,
    a.data_matricula,
    a.data_cancelamento,
    case
        when c.data < a.data_matricula then 'antes da matricula'
        else 'depois do cancelamento'
    end                 as motivo
from {{ ref('stg_checkins') }} c
join {{ ref('stg_aluno') }} a
    on a.id_aluno = c.id_aluno
where c.data < a.data_matricula
   or c.data > a.data_cancelamento
