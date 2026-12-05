with fonte as (

    select * from {{ source('raw', 'dim_plano') }}

)

select
    id_plano::integer                                as id_plano,
    nullif(trim(nome_plano), '')::text               as nome_plano,
    valor_mensal::numeric(10,2)                      as valor_mensal,
    fidelidade_meses::integer                        as fidelidade_meses,
    case upper(trim(acesso_todas_unidades))
        when 'S' then true
        when 'N' then false
    end                                              as acesso_todas_unidades,
    case upper(trim(inclui_aulas_coletivas))
        when 'S' then true
        when 'N' then false
    end                                              as inclui_aulas_coletivas
from fonte
