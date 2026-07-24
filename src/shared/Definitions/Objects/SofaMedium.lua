-- ObjectDefinition — sofá mediano (GAM-001).
return {
    ObjectId = "sofa_medium",
    Size = "medium",
    -- Demanda 1: un medium NO penaliza a un cargador solo (D6). La fricción
    -- vive en el pooling de los objetos de demanda > 1, no en el tamaño.
    Demand = 1,
    Properties = {},
}
