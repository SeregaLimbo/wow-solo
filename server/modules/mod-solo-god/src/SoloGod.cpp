#include "Chat.h"
#include "ChatCommand.h"
#include "CommandScript.h"
#include "DataMap.h"
#include "Player.h"
#include "RBAC.h"
#include "SpellInfo.h"
#include "UnitScript.h"
#include "World.h"
#include "WorldSession.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <limits>
#include <unordered_map>

using namespace Acore::ChatCommands;

namespace
{
std::string const settingsKey = "SoloGod";

struct SoloGodSettings : DataMap::Base
{
    std::array<int32, MAX_STATS> StatBonuses{};
    std::unordered_map<uint32, float> SpellDamage;
    bool FastFlight = false;
    float OutgoingDamage = 1.0f;
};

class SoloGodSpells final : public UnitScript
{
public:
    SoloGodSpells() : UnitScript("SoloGodSpells", true, { UNITHOOK_MODIFY_SPELL_DAMAGE_TAKEN,
        UNITHOOK_MODIFY_MELEE_DAMAGE, UNITHOOK_MODIFY_PERIODIC_DAMAGE_AURAS_TICK }) {}

    void ModifyMeleeDamage(Unit* target, Unit* attacker, uint32& damage) override
    {
        ScaleOutgoingDamage(target, attacker, damage);
    }

    void ModifyPeriodicDamageAurasTick(Unit* target, Unit* attacker, uint32& damage, SpellInfo const* spell) override
    {
        // The core also calls this hook for periodic healing.
        if (spell && !spell->HasAura(SPELL_AURA_PERIODIC_HEAL) && !spell->HasAura(SPELL_AURA_OBS_MOD_HEALTH))
            ScaleOutgoingDamage(target, attacker, damage);
    }

    void ModifySpellDamageTaken(Unit* target, Unit* attacker, int32& damage, SpellInfo const* spell) override
    {
        if (!attacker || !attacker->IsPlayer() || !spell || damage <= 0)
            return;

        auto const* settings = attacker->CustomData.Get<SoloGodSettings>(settingsKey);
        if (!settings)
            return;

        auto const modifier = settings->SpellDamage.find(spell->Id);
        double multiplier = attacker != target ? settings->OutgoingDamage : 1.0;
        if (modifier != settings->SpellDamage.end())
            multiplier *= modifier->second;

        damage = ScaleDamage(damage, multiplier);
    }

private:
    static int32 ScaleDamage(double damage, double multiplier)
    {
        double const adjusted = std::round(damage * multiplier);
        return static_cast<int32>(std::min(adjusted, static_cast<double>(std::numeric_limits<int32>::max())));
    }

    static void ScaleOutgoingDamage(Unit* target, Unit* attacker, uint32& damage)
    {
        if (!attacker || attacker == target || !attacker->IsPlayer() || !damage)
            return;

        auto const* settings = attacker->CustomData.Get<SoloGodSettings>(settingsKey);
        if (settings && settings->OutgoingDamage != 1.0f)
            damage = static_cast<uint32>(ScaleDamage(damage, settings->OutgoingDamage));
    }
};

class SoloGodCommands final : public CommandScript
{
public:
    SoloGodCommands() : CommandScript("SoloGodCommands") {}

    ChatCommandTable GetCommands() const override
    {
        static ChatCommandTable subcommands =
        {
            { "xp",    HandleXP,    rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No },
            { "rates", HandleRates, rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No },
            { "stat",  HandleStat,  rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No },
            { "spell", HandleSpell, rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No },
            { "damage", HandleDamage, rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No },
            { "speed", HandleSpeed, rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No },
            { "fly",   HandleFly,   rbac::RBAC_PERM_COMMAND_ACCOUNT_SET_SECLEVEL, Console::No }
        };
        static ChatCommandTable commands =
        {
            { "sologod", subcommands }
        };
        return commands;
    }

private:
    static bool HandleDamage(ChatHandler* handler, float multiplier)
    {
        if (!IsAdministrator(handler))
            return true;

        if (!std::isfinite(multiplier) || multiplier < 0 || multiplier > 100)
        {
            handler->SendSysMessage("Use an outgoing damage multiplier from 0 to 100.");
            return true;
        }

        auto* settings = handler->GetPlayer()->CustomData.GetDefault<SoloGodSettings>(settingsKey);
        settings->OutgoingDamage = multiplier;
        handler->PSendSysMessage("Solo God: outgoing damage x{}.", multiplier);
        return true;
    }

    static bool IsAdministrator(ChatHandler* handler)
    {
        if (handler->GetSession()->GetSecurity() >= SEC_ADMINISTRATOR)
            return true;

        handler->SendSysMessage("Solo God requires an administrator account.");
        return false;
    }

    static bool HandleXP(ChatHandler* handler, float quests, float kills)
    {
        if (!IsAdministrator(handler))
            return true;

        if (!std::isfinite(quests) || !std::isfinite(kills) || quests < 0 || kills < 0 || quests > 100 || kills > 100)
        {
            handler->SendSysMessage("Use XP multipliers from 0 to 100.");
            return true;
        }

        sWorld->setRate(RATE_XP_QUEST, quests);
        sWorld->setRate(RATE_XP_KILL, kills);
        return HandleRates(handler);
    }

    static bool HandleRates(ChatHandler* handler)
    {
        if (IsAdministrator(handler))
            handler->PSendSysMessage("Solo God: quest XP x{}, kill XP x{}.", sWorld->getRate(RATE_XP_QUEST), sWorld->getRate(RATE_XP_KILL));

        return true;
    }

    static bool HandleStat(ChatHandler* handler, uint8 stat, int32 amount)
    {
        if (!IsAdministrator(handler))
            return true;

        if (stat >= MAX_STATS || amount < 0 || amount > 10000)
        {
            handler->SendSysMessage("Choose a primary stat and a bonus from 0 to 10000.");
            return true;
        }

        Player* player = handler->GetPlayer();
        auto* settings = player->CustomData.GetDefault<SoloGodSettings>(settingsKey);
        int32 const delta = amount - settings->StatBonuses[stat];
        settings->StatBonuses[stat] = amount;
        player->HandleStatFlatModifier(static_cast<UnitMods>(UNIT_MOD_STAT_START + stat), TOTAL_VALUE, delta, true);
        handler->PSendSysMessage("Solo God: primary stat bonus is now +{}.", amount);
        return true;
    }

    static bool HandleSpell(ChatHandler* handler, SpellInfo const* spell, float multiplier)
    {
        if (!IsAdministrator(handler))
            return true;

        if (!std::isfinite(multiplier) || multiplier < 0 || multiplier > 100)
        {
            handler->SendSysMessage("Use a spell damage multiplier from 0 to 100.");
            return true;
        }

        auto& modifiers = handler->GetPlayer()->CustomData.GetDefault<SoloGodSettings>(settingsKey)->SpellDamage;
        if (multiplier == 1.0f)
            modifiers.erase(spell->Id);
        else
            modifiers[spell->Id] = multiplier;

        handler->PSendSysMessage("Solo God: direct damage for spell {} is now x{}.", spell->Id, multiplier);
        return true;
    }

    static void SetMovementSpeed(Player* player, float multiplier)
    {
        for (UnitMoveType const type : { MOVE_WALK, MOVE_RUN, MOVE_RUN_BACK, MOVE_SWIM, MOVE_SWIM_BACK,
                                       MOVE_FLIGHT, MOVE_FLIGHT_BACK })
            player->SetSpeed(type, multiplier, true);
    }

    static Player* GetMovementPlayer(ChatHandler* handler)
    {
        if (!IsAdministrator(handler))
            return nullptr;

        Player* player = handler->GetPlayer();
        if (player->IsInFlight() || player->GetVehicle() || player->IsBeingTeleported())
        {
            handler->SendSysMessage("Solo God: wait until taxi, vehicle or teleport travel is over.");
            return nullptr;
        }

        return player;
    }

    static bool HandleSpeed(ChatHandler* handler, float multiplier)
    {
        Player* player = GetMovementPlayer(handler);
        if (!player)
            return true;

        if (!std::isfinite(multiplier) || multiplier < 0.1f || multiplier > 50.0f)
        {
            handler->SendSysMessage("Use a movement speed multiplier from 0.1 to 50.");
            return true;
        }

        SetMovementSpeed(player, multiplier);
        handler->PSendSysMessage("Solo God: movement speed x{}.", multiplier);
        return true;
    }

    static bool HandleFly(ChatHandler* handler, Optional<bool> enable)
    {
        Player* player = GetMovementPlayer(handler);
        if (!player)
            return true;

        // The client acknowledges flight permission asynchronously. Toggle the requested state.
        auto* settings = player->CustomData.GetDefault<SoloGodSettings>(settingsKey);
        settings->FastFlight = enable.value_or(!settings->FastFlight);
        if (settings->FastFlight)
        {
            player->SetCanFly(true);
            player->SetSpeed(MOVE_FLIGHT, 20.0f, true);
            player->SetSpeed(MOVE_FLIGHT_BACK, 20.0f, true);
            handler->SendSysMessage("Solo God: flight x20. Jump to take off.");
        }
        else
        {
            SetMovementSpeed(player, 1.0f);
            player->SetCanFly(false);
            handler->SendSysMessage("Solo God: flight off, movement speed x1.");
        }

        return true;
    }
};
}

void Addmod_solo_godScripts()
{
    new SoloGodCommands();
    new SoloGodSpells();
}
