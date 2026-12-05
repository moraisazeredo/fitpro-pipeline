with fonte as (

    select * from {{ source('raw', 'fato_pagamentos') }}

)

select
    id_pagamento::integer                            as id_pagamento,
    id_aluno::integer                                as id_aluno,
    nullif(trim(competencia), '')::text              as competencia,
    -- 1o dia do mes da competencia, para facilitar joins com datas
    to_date(nullif(trim(competencia), ''), 'YYYY-MM') as competencia_inicio,
    nullif(trim(data_vencimento), '')::date          as data_vencimento,
    nullif(trim(data_pagamento), '')::date           as data_pagamento,
    valor::numeric(10,2)                             as valor,
    nullif(trim(status_pagamento), '')::text         as status_pagamento,
    nullif(trim(metodo), '')::text                   as metodo
from fonte
