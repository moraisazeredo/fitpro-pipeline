-- Validação 3: aluno ativo = data_cancelamento nula.
-- Retorna alunos cujo status contradiz a data de cancelamento:
-- "Ativo" com data_cancelamento preenchida, ou "Cancelado" sem data_cancelamento.
-- Zero linhas = passou. Severidade warn: só reporta.
{{ config(severity='warn') }}

select
    id_aluno,
    status,
    data_cancelamento,
    case
        when status = 'Ativo' then 'ativo com data_cancelamento'
        else 'cancelado sem data_cancelamento'
    end as motivo
from {{ ref('stg_aluno') }}
where (status = 'Ativo' and data_cancelamento is not null)
   or (status = 'Cancelado' and data_cancelamento is null)
