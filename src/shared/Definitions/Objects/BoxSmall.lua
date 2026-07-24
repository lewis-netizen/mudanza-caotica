-- ObjectDefinition — caja pequeña (GAM-001).
-- Identidad y configuración. La apariencia placeholder viene de
-- GameplayConfig.PLACEHOLDER_OBJECT_SIZES — nunca de esta definición.
return {
    ObjectId = "box_small",
    Size = "small",
    -- Cargadores que el objeto exige (§2.3, DL-047). Demanda 1: un jugador la
    -- cubre solo, luego va a velocidad normal — la fricción no vive aquí (D6).
    Demand = 1,
    Properties = {},
}
