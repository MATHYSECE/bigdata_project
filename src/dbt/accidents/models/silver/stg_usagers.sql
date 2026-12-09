-- grav: 1 unhurt, 2 killed, 3 hospitalised, 4 slightly injured
with source as (
    select * from {{ source('bronze', 'usagers') }}
),

typed as (
    select
        {{ clean_id('id_usager') }} as id_usager,
        {{ clean_id('id_vehicule') }} as id_vehicule,
        trim("Num_Acc") as num_acc,
        trim(num_veh) as num_veh,
        {{ clean_int('catu') }} as categorie_usager,
        {{ clean_int('grav') }} as gravite,
        {{ clean_int('sexe') }} as sexe,
        {{ clean_int('an_nais') }} as annee_naissance,
        {{ clean_int('trajet') }} as motif_trajet,
        {{ clean_int('secu1') }} as equipement_secu
    from source
)

select
    *,
    case gravite
        when 1 then 'indemne'
        when 2 then 'tue'
        when 3 then 'hospitalise'
        when 4 then 'blesse_leger'
    end as gravite_libelle,
    2024 - annee_naissance as age
from typed
qualify row_number() over (partition by id_usager order by num_acc) = 1
