-- Rules/CarryRules.lua
-- Núcleo PURO de decisión de transporte (functional core / imperative shell).
-- CarryManager (la cáscara effectful) obtiene los hechos del mundo (estado del
-- objeto, distancia, si el jugador ya carga) y delega la DECISIÓN aquí; luego
-- ejecuta el efecto. Esta separación hace la validación testeable en Lune sin
-- DataModel — CarryManager es effect-heavy y no puede cargarse aislado.
--
-- Módulo puro: sin acceso a game/servicios. Lune-compatible por construcción.

local CarryRules = {}

export type InteractionFacts = {
    exists: boolean, -- el objeto existe en ObjectManager
    state: string, -- ObjectState del objeto (free/being_carried/delivered)
    leaderId: number?, -- líder actual si being_carried
    isLarge: boolean, -- def.Size == "large"
    supportAvailable: boolean?, -- large: hay otro jugador en supportRange (GAM-006)
    alreadyCarrying: boolean, -- el jugador ya carga otro objeto
    inRange: boolean, -- dentro de MAX_INTERACT_RANGE
    playerId: number, -- UserId del jugador que interactúa
}

-- Acción resultante que la cáscara debe ejecutar.
export type Decision = "pickup" | "drop" | "ignore"

--- Decide qué hacer ante un InteractObject, dado el estado del mundo.
--- Regla (GAM-003/GAM-006, §4.2): validación server-side de tipo/existencia/
--- rango/estado.
--- - objeto being_carried por este jugador (líder) → drop
--- - objeto being_carried por otro → ignore (solo el líder suelta)
--- - objeto free, en rango, jugador libre, no large → pickup
--- - large: además requiere soporte disponible (otro jugador en supportRange,
---   Dependencia Social §2.1) — sin soporte → ignore
--- - cualquier otro caso → ignore
function CarryRules.decideInteraction(
    facts: InteractionFacts,
    states: { FREE: string, BEING_CARRIED: string }
): Decision
    if not facts.exists then
        return "ignore"
    end

    if facts.state == states.BEING_CARRIED then
        if facts.leaderId == facts.playerId then
            return "drop"
        end
        return "ignore"
    end

    if facts.state ~= states.FREE then
        return "ignore"
    end

    if facts.alreadyCarrying or not facts.inRange then
        return "ignore"
    end

    -- Un large es PICKUP por el líder aun sin soporte (§4.13, D8). NO hay
    -- compuerta: una regla que impide iniciar la interacción está prohibida —
    -- impone lo que no emana de la entidad (D8 · C3). La resistencia es
    -- intrínseca y la aporta `carryEfficiency`: solo, el líder lo mueve a 0.5;
    -- con soporte, a 1. Se mueve pobre, no se queda quieto.
    return "pickup"
end

--- Elige el jugador de soporte: el candidato más cercano dentro de rango.
--- `candidates` = { { id, distSq } } (otros jugadores, nunca el líder).
--- Retorna su id, o nil si ninguno está en rango. Puro (GAM-006/GAM-007).
function CarryRules.chooseSupport(candidates: { { id: number, distSq: number } }, rangeSq: number): number?
    local bestId: number? = nil
    local bestSq = rangeSq
    for _, candidate in ipairs(candidates) do
        if candidate.distSq <= bestSq then
            bestSq = candidate.distSq
            bestId = candidate.id
        end
    end
    return bestId
end

export type SupportFacts = {
    currentSupportInRange: boolean, -- el soporte actual sigue dentro de supportRange
    replacementId: number?, -- otro candidato en rango (chooseSupport), si lo hay
}

--- Evalúa el soporte de un carry large (GAM-007). Retorna la acción:
---   "keep"     el soporte actual sigue válido
---   "reassign" otro jugador en rango toma el relevo
---   "degraded" sin soporte: la eficiencia baja a `carryEfficiency(demand, 1)`
---              y el objeto PERMANECE cargado
--- Perder el soporte DEGRADA, nunca obliga a soltar (DL-047): forzar la caída
--- es la misma cerradura que D8 prohíbe. Por eso NO hay tolerancia ni timeout —
--- no queda nada que temporizar: la eficiencia es función del número de
--- cargadores presentes, y se recomputa al cambiar ese conjunto. Puro.
function CarryRules.evaluateSupport(facts: SupportFacts): string
    if facts.currentSupportInRange then
        return "keep"
    end
    if facts.replacementId ~= nil then
        return "reassign"
    end
    return "degraded"
end

--- Eficiencia de transporte por POOLING (§4.13, DL-047; claims D6 y D8).
--- La forma se deriva, no se elige:
---   · carriers >= demand → 1: la demanda está cubierta, sin penalización.
---     Un objeto de demanda 1 con un cargador va normal (D6).
---   · carriers <  demand → carriers/demand: degrada de forma continua.
---     NUNCA llega a 0 con al menos un cargador, porque un factor 0
---     equivaldría a bloquear el inicio del carry — y una regla que impide
---     iniciar la interacción está prohibida (D8, C3). El líder siempre
---     puede engancharlo: se mueve pobre, no se queda quieto.
---   · perder soporte DEGRADA (vuelve a carriers/demand), no obliga a soltar.
--- La magnitud concreta cae de la razón demanda/cargadores en vez de una
--- constante mágica: un large (demand 2) en solitario da 0.5.
function CarryRules.carryEfficiency(demand: any, carriers: any): number
    if type(demand) ~= "number" or demand <= 0 then
        return 1
    end
    if type(carriers) ~= "number" or carriers <= 0 then
        return 0
    end
    if carriers >= demand then
        return 1
    end
    return carriers / demand
end

--- Velocidad efectiva al cargar: aplica el multiplicador solo si es válido
--- (número en (0,1)). Devuelve la velocidad previa intacta si no aplica.
--- El caller decide qué hacer con el resultado (DL-027: nunca pisa con constante).
function CarryRules.carrySpeed(previousWalkSpeed: number, multiplier: any): number
    if type(multiplier) == "number" and multiplier > 0 and multiplier < 1 then
        return previousWalkSpeed * multiplier
    end
    return previousWalkSpeed
end

return CarryRules
