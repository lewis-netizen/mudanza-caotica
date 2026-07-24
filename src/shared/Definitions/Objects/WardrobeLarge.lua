-- ObjectDefinition — ropero grande (GAM-001).
return {
    ObjectId = "wardrobe_large",
    Size = "large",
    -- Demanda 2: excede la capacidad individual, y ese exceso ES lo que genera
    -- el pooling (D6). Solo, el líder lo mueve a carryEfficiency(2,1) = 0.5.
    Demand = 2,
    Properties = {
        -- Rango (studs) en el que el soporte debe mantenerse del líder. GAM-006.
        supportRange = 8,
        -- Segundos de tolerancia sin soporte antes de que el objeto caiga. GAM-007.
        supportTimeout = 3,
    },
}
