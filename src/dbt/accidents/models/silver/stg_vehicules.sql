with source as (
    select * from {{ source('bronze', 'vehicules') }}
)

select
    {{ clean_id('id_vehicule') }} as id_vehicule,
    trim("Num_Acc") as num_acc,
    trim(num_veh) as num_veh,
    {{ clean_int('catv') }} as categorie_vehicule,
    {{ clean_int('obs') }} as obstacle_fixe,
    {{ clean_int('obsm') }} as obstacle_mobile,
    {{ clean_int('choc') }} as point_choc,
    {{ clean_int('manv') }} as manoeuvre,
    {{ clean_int('motor') }} as motorisation
from source
qualify row_number() over (partition by {{ clean_id('id_vehicule') }} order by num_acc) = 1
