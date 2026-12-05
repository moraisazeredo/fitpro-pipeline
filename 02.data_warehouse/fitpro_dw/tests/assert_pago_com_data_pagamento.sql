-- Validação 7: coerência do pagamento.
-- Retorna mensalidades com status de pago ("Pago" ou "Pago em atraso") sem data_pagamento,
-- e também o inverso: status em aberto/estornado com data_pagamento preenchida.
-- Zero linhas = passou. Severidade warn: o slide pede "validar e reportar".
{{ config(severity='warn') }}

select
    id_pagamento,
    id_aluno,
    competencia,
    status_pagamento,
    data_pagamento,
    case
        when status_pagamento in ('Pago', 'Pago em atraso') then 'pago sem data_pagamento'
        else 'nao pago com data_pagamento'
    end as motivo
from {{ ref('stg_pagamentos') }}
where (status_pagamento in ('Pago', 'Pago em atraso') and data_pagamento is null)
   or (status_pagamento = 'Em aberto' and data_pagamento is not null)
