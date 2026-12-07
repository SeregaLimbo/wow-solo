#include "Chat.h"
#include "ChatCommand.h"
#include "CommandScript.h"
#include "Player.h"
#include "RBAC.h"

using namespace Acore::ChatCommands;

namespace
{
class SoloMeleeCommands final : public CommandScript
{
public:
    SoloMeleeCommands() : CommandScript("SoloMeleeCommands") {}

    ChatCommandTable GetCommands() const override
    {
        static ChatCommandTable subcommands =
        {
            { "off",   HandleOff,   rbac::RBAC_PERM_COMMAND_GM, Console::No },
            { "on",    HandleOn,    rbac::RBAC_PERM_COMMAND_GM, Console::No },
            { "swing", HandleSwing, rbac::RBAC_PERM_COMMAND_GM, Console::No }
        };
        static ChatCommandTable commands =
        {
            { "solomelee", subcommands }
        };
        return commands;
    }

private:
    static bool HandleOn(ChatHandler* handler)
    {
        Player* player = handler->GetPlayer();
        if (!player->IsClass(CLASS_WARRIOR) && !player->IsClass(CLASS_ROGUE))
        {
            handler->SendSysMessage("Manual melee is available to warriors and rogues.");
            return true;
        }

        player->SetAutoMeleeEnabled(false);
        handler->SendSysMessage("Manual melee enabled.");
        return true;
    }

    static bool HandleOff(ChatHandler* handler)
    {
        handler->GetPlayer()->SetAutoMeleeEnabled(true);
        handler->SendSysMessage("Automatic melee enabled.");
        return true;
    }

    static bool HandleSwing(ChatHandler* handler)
    {
        Player* player = handler->GetPlayer();
        if (player->IsAutoMeleeEnabled())
            return true;

        if (!player->IsAlive() || player->IsMounted() || player->GetVehicle() ||
            player->HasUnitState(UNIT_STATE_CHARGING) || !player->HasWeaponForAttack(BASE_ATTACK) ||
            (!player->IsClass(CLASS_ROGUE) && player->HasWeapon(OFF_ATTACK)))
            return true;

        Unit* target = player->GetSelectedUnit();
        if (!target || !target->IsAlive() || !player->IsValidAttackTarget(target) ||
            !player->IsWithinMeleeRange(target))
            return true;

        player->AttackerStateUpdate(target, BASE_ATTACK);
        return true;
    }
};
}

void Addmod_solo_meleeScripts()
{
    new SoloMeleeCommands();
}
