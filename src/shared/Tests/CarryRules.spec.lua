-- CarryRules.spec.lua — núcleo puro de decisión de transporte (functional core).
-- Compatibilidad con Lune: el módulo se recibe como parámetro.

return function(CarryRules)
    if not CarryRules then
        describe("CarryRules", function()
            it("SKIP — módulo no implementado todavía", function() end)
        end)
        return
    end

    local STATES = { FREE = "free", BEING_CARRIED = "being_carried" }

    local function facts(overrides)
        local f = {
            exists = true,
            state = "free",
            leaderId = nil,
            isLarge = false,
            alreadyCarrying = false,
            inRange = true,
            playerId = 1,
        }
        for k, v in pairs(overrides) do
            f[k] = v
        end
        return f
    end

    describe("decideInteraction — pickup", function()
        it("objeto free, en rango, jugador libre, no large → pickup", function()
            expect(CarryRules.decideInteraction(facts({}), STATES)).to.equal("pickup")
        end)
    end)

    describe("decideInteraction — ignore", function()
        it("objeto inexistente → ignore", function()
            expect(CarryRules.decideInteraction(facts({ exists = false }), STATES)).to.equal("ignore")
        end)
        it("fuera de rango → ignore", function()
            expect(CarryRules.decideInteraction(facts({ inRange = false }), STATES)).to.equal("ignore")
        end)
        it("jugador ya carga otro → ignore", function()
            expect(CarryRules.decideInteraction(facts({ alreadyCarrying = true }), STATES)).to.equal("ignore")
        end)
        it("delivered → ignore", function()
            expect(CarryRules.decideInteraction(facts({ state = "delivered" }), STATES)).to.equal("ignore")
        end)
    end)

    describe("decideInteraction — large (GAM-006)", function()
        it("large SIN soporte → PICKUP: el líder siempre puede iniciar (D8)", function()
            -- Bloquear el inicio es la cerradura que D8 prohíbe. La resistencia
            -- la aporta carryEfficiency (0.5 en solitario), no una compuerta.
            expect(CarryRules.decideInteraction(facts({ isLarge = true, supportAvailable = false }), STATES)).to.equal(
                "pickup"
            )
        end)
        it("large CON soporte en rango → pickup", function()
            expect(CarryRules.decideInteraction(facts({ isLarge = true, supportAvailable = true }), STATES)).to.equal(
                "pickup"
            )
        end)
        it("large con soporte pero fuera de rango del líder → ignore", function()
            local f = facts({ isLarge = true, supportAvailable = true, inRange = false })
            expect(CarryRules.decideInteraction(f, STATES)).to.equal("ignore")
        end)
    end)

    describe("chooseSupport (GAM-006)", function()
        it("elige el candidato más cercano dentro de rango", function()
            local candidates = { { id = 10, distSq = 50 }, { id = 20, distSq = 9 }, { id = 30, distSq = 30 } }
            expect(CarryRules.chooseSupport(candidates, 64)).to.equal(20)
        end)
        it("ninguno en rango → nil", function()
            local candidates = { { id = 10, distSq = 100 }, { id = 20, distSq = 81 } }
            expect(CarryRules.chooseSupport(candidates, 64)).to.equal(nil)
        end)
        it("sin candidatos → nil", function()
            expect(CarryRules.chooseSupport({}, 64)).to.equal(nil)
        end)
        it("en el borde exacto del rango → cuenta como dentro", function()
            expect(CarryRules.chooseSupport({ { id = 7, distSq = 64 } }, 64)).to.equal(7)
        end)
    end)

    describe("decideInteraction — drop", function()
        it("being_carried por el mismo jugador (líder) → drop", function()
            local f = facts({ state = "being_carried", leaderId = 1, playerId = 1 })
            expect(CarryRules.decideInteraction(f, STATES)).to.equal("drop")
        end)
        it("being_carried por OTRO jugador → ignore (solo el líder suelta)", function()
            local f = facts({ state = "being_carried", leaderId = 2, playerId = 1 })
            expect(CarryRules.decideInteraction(f, STATES)).to.equal("ignore")
        end)
    end)

    describe("evaluateSupport (GAM-007)", function()
        local function supportFacts(overrides)
            local f = { currentSupportInRange = false, replacementId = nil }
            for k, v in pairs(overrides) do
                f[k] = v
            end
            return f
        end

        it("soporte actual en rango → keep", function()
            expect(CarryRules.evaluateSupport(supportFacts({ currentSupportInRange = true }))).to.equal("keep")
        end)
        it("soporte fuera pero hay reemplazo en rango → reassign", function()
            expect(CarryRules.evaluateSupport(supportFacts({ replacementId = 42 }))).to.equal("reassign")
        end)
        it("sin soporte → DEGRADED, nunca drop: perder soporte degrada (D8)", function()
            -- Obligar a soltar por perder soporte es la misma cerradura que D8
            -- prohíbe. La eficiencia baja; el objeto permanece cargado.
            expect(CarryRules.evaluateSupport(supportFacts({}))).to.equal("degraded")
        end)
        it("el soporte vuelve → keep (el carry continúa sin interrupción)", function()
            expect(CarryRules.evaluateSupport(supportFacts({ currentSupportInRange = true }))).to.equal("keep")
        end)
        it("ninguna entrada produce `drop`: no hay caída por pérdida de soporte", function()
            local cases = {
                { currentSupportInRange = true },
                { replacementId = 7 },
                {},
            }
            for _, c in ipairs(cases) do
                expect(CarryRules.evaluateSupport(supportFacts(c)) ~= "drop").to.equal(true)
            end
        end)
    end)

    describe("carryEfficiency", function()
        it("demanda cubierta → sin penalización", function()
            expect(CarryRules.carryEfficiency(1, 1)).to.equal(1)
            expect(CarryRules.carryEfficiency(2, 2)).to.equal(1)
        end)
        it("large en solitario → degrada a la razón, no bloquea (D8)", function()
            expect(CarryRules.carryEfficiency(2, 1)).to.equal(0.5)
        end)
        it("con al menos un cargador el factor NUNCA es 0: bloquear iniciar está prohibido", function()
            expect(CarryRules.carryEfficiency(10, 1) > 0).to.equal(true)
        end)
        it("cargadores de sobra no superan 1", function()
            expect(CarryRules.carryEfficiency(2, 5)).to.equal(1)
        end)
        it("demanda inválida → sin penalización", function()
            expect(CarryRules.carryEfficiency(0, 1)).to.equal(1)
            expect(CarryRules.carryEfficiency(nil, 1)).to.equal(1)
        end)
    end)

    describe("carrySpeed", function()
        it("aplica multiplicador válido en (0,1)", function()
            expect(CarryRules.carrySpeed(16, 0.5)).to.equal(8)
        end)
        it("multiplicador inválido (≥1) → velocidad intacta", function()
            expect(CarryRules.carrySpeed(16, 1)).to.equal(16)
        end)
        it("multiplicador nil → velocidad intacta", function()
            expect(CarryRules.carrySpeed(16, nil)).to.equal(16)
        end)
    end)
end
