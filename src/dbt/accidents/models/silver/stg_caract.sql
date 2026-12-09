-- One row per accident: typed date and codes, decimal coordinates, zone label
with source as (
    select * from {{ source('bronze', 'caract') }}
),

typed as (
    select
        trim("Num_Acc") as num_acc,
        make_date(
            try_cast(trim(an) as integer),
            try_cast(trim(mois) as integer),
            try_cast(trim(jour) as integer)
        ) as date_accident,
        try_cast(trim(hrmn) as time) as heure,
        {{ clean_int('lum') }} as luminosite,
        upper(trim(dep)) as dep,
        trim(com) as code_commune,
        {{ clean_int('agg') }} as agg,
        {{ clean_int('"int"') }} as intersection,
        {{ clean_int('atm') }} as conditions_atmo,
        {{ clean_int('col') }} as type_collision,
        -- Coordinates use a decimal comma: "43,41766000"
        try_cast(replace(trim(lat), ',', '.') as double) as latitude,
        try_cast(replace(trim(long), ',', '.') as double) as longitude
    from source
)

select
    *,
    case agg when 1 then 'hors_agglomeration' when 2 then 'agglomeration' end as zone
from typed
qualify row_number() over (partition by num_acc order by date_accident) = 1
