-- 设置已启用自动解析化
-- TELEGRAM:@RJTOOL @BYRJ6
-- 解包层数: 0；移除诱饵行: 0；还原字符串: 141

local BRPlayerCharacterBase = {
  ServerRPC = {},
  ClientRPC = {},
  MulticastRPC = {},
  LuaEventContainer = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_NearDeathGiveupRescue = {
  Reliable = true,
  Params = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_CarryDeadBox = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Object
  }
}
BRPlayerCharacterBase.ServerRPC.RPC_Server_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.MulticastRPC.MulticastRPC_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.ClientRPC.RPC_Client_SetShouldCheckPassWall = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Bool
  }
}
local ENetRole = import("ENetRole")
local EPawnState = import("EPawnState")
local ESpecialMovementType = import("ESpecialMovementType")
local ESpiderSwingMoveState = import("ESpiderSwingMoveState")
local ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
local EParachuteState = import("EParachuteState")
local EMovementMode = import("EMovementMode")
local EStateType = import("EStateType")
local ESTEPoseState = import("ESTEPoseState")
local EGameModeType = import("EGameModeType")
local STExtraGameStateBase = import("STExtraGameStateBase")
local UKismetSystemLibrary = import("KismetSystemLibrary")
local USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
local GameplayData = require("GameLua.GameCore.Data.GameplayData")
local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
local MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

function BRPlayerCharacterBase:ctor()
end

function BRPlayerCharacterBase:_PostConstruct()
  BRPlayerCharacterBase.__super._PostConstruct(self)
  self:InitAddSpecialMoveInfo()
  self.bCanNearDeathGiveup = true
  print(bWriteLog and "BRPlayerCharacterBase:_PostConstruct bCanNearDeathGiveup true")
end

function BRPlayerCharacterBase:ReceiveBeginPlay()
  BRPlayerCharacterBase.__super.ReceiveBeginPlay(self)
  self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
  if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
    local CheckFallingDistanceComponent_C = import("CheckFallingDistanceComponent")
    if slua.isValid(CheckFallingDistanceComponent_C) and not slua.isValid(self:GetComponentByClass(CheckFallingDistanceComponent_C)) then
      print(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay Add CheckFallingDistanceComponent")
      Game:AddComponent(CheckFallingDistanceComponent_C, self, "CheckFallingDistanceComponent")
    end
  end
  if slua.isValid(self.STCharacterMovement) then
    self.STCharacterMovement.bPositiveBlowUp = true
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy then
    self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
    self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
    self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", {
      AttrName = {
        "bCanSelfRescue"
      }
    }, self.CharacterAttrChangeEvent, self)
  end
  if Client then
    printf(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay, PlayerKey:%u ", self.PlayerKey)
    GameplayData.AddCharacter(self.Object)
  else
    self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE, {
      [1] = "FinishedState"
    }, self.HandleFinishedState, self)
  end
end

function BRPlayerCharacterBase:CharacterAttrChangeEvent(uPawn, AttrName, AttrVal)
  BRPlayerCharacterBase.__super.CharacterAttrChangeEvent(self, uPawn, AttrName, AttrVal)
  if self.Object ~= uPawn then
    return
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and AttrName == "bCanSelfRescue" then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:OnPawnStateChange(PawnState)
  print("BRPlayerCharacterBase:OnPawnStateChange:", PawnState)
  if PawnState == EPawnState.SwitchPP then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:HandleFinishedState()
  print(bWriteLog and "BRPlayerCharacterBase:HandleFinishedState", self.STCharacterMovement)
  if slua.isValid(self.STCharacterMovement) and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
    local EDynamicSimpleQueryConfigDisableMask = import("EDynamicSimpleQueryConfigDisableMask")
    self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(EDynamicSimpleQueryConfigDisableMask.Bit0, true)
  end
end

function BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent()
  if CGameMode and CGameMode.GameModeType and CGameState and CGameState.GameModeID then
    local GameModeType = CGameMode.GameModeType
    local GameModeID = tonumber(CGameState.GameModeID)
    local bModeTypeSatisfy = GameModeType == EGameModeType.ETypicalGameMode or GameModeType == EGameModeType.EFourInOneGameMode or GameModeType == EGameModeType.EHeavyWeaponGameMode
    local bModeIDSatisfy = not MatchModeIds[GameModeID]
    print(bWriteLog and bWriteLog and "BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent:", GameModeType, GameModeID, bModeTypeSatisfy, bModeIDSatisfy)
    return bModeTypeSatisfy and bModeIDSatisfy
  end
  return false
end

function BRPlayerCharacterBase:LuaHandleParachuteStateChanged(LastParachuteState, NewParachuteState)
  BRPlayerCharacterBase.__super.LuaHandleParachuteStateChanged(self, LastParachuteState, NewParachuteState)
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if NewParachuteState == EParachuteState.PS_Opening then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
          uCurrentPlayerControl.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
        end
      elseif NewParachuteState == EParachuteState.PS_None then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
          uCurrentPlayerControl.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
        end
        if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
          uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
        end
      end
    end
  end
end

function BRPlayerCharacterBase:OnLanded()
  printf("BRPlayerCharacterBase:OnLanded PlayerKey:%d", self.PlayerKey)
  if self.HandleOnLanded then
    self:HandleOnLanded(-1)
  end
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
      end
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ResetCheckShowUI then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ResetCheckShowUI()
      end
    end
  end
end

function BRPlayerCharacterBase:ReceiveEndPlay(EndPlayReason)
  BRPlayerCharacterBase.__super.ReceiveEndPlay(self, EndPlayReason)
  if Client then
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:IsWarGameMode()
  local uGameState = GameplayData:GetGameState()
  if slua.isValid(uGameState) and Game:IsClassOf(uGameState, STExtraGameStateBase) then
    return uGameState.GameModeType == EGameModeType.EWarGameMode
  else
    return false
  end
end

function BRPlayerCharacterBase:BPOnRecycled()
  print(bWriteLog and string.format("%s BPOnRecycled()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:BPOnRespawned()
  print(bWriteLog and string.format("%s BPOnRespawned()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:ReceiveOnRecycle()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnRecycle()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ReceiveOnSpawn()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnSpawn()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.AddCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ResetMeshRelativeLocationAndRotation()
  if Game:IsValid(self.Object) and Game:IsValid(self.Mesh) then
    local uDefaultMeshRot = FRotator(0, -90, 0)
    local uDefaultMeshRelativeLoc = FVector(0, 0, 0)
    if self.Mesh.K2_SetRelativeRotation then
      self.Mesh:K2_SetRelativeRotation(uDefaultMeshRot, false, nil, false)
    end
    self:CacheInitialMeshOffset(uDefaultMeshRelativeLoc, uDefaultMeshRot)
    local vRelativeRot = self.Mesh.RelativeRotation
    local vBaseRotationOffset = self.BaseRotationOffset
    local vBaseRotation = Game:QuatToRotator(vBaseRotationOffset)
    print(bWriteLog and bWriteLog and string.format("%s ResetMeshRelativeLocationAndRotation() Mesh.RelativeRotation: %s %s %s   Pawn.BaseRotationOffset:%s %s %s ", Game:GetPlainName(self.Object), tostring(vRelativeRot.Pitch), tostring(vRelativeRot.Yaw), tostring(vRelativeRot.Roll), tostring(vBaseRotation.Pitch), tostring(vBaseRotation.Yaw), tostring(vBaseRotation.Roll)))
  end
end

function BRPlayerCharacterBase:HandleOnMovementModeChangedNew()
  print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged11")
  if Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Swimming and self:CheckBaseIsMoveable() then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged22")
    self.CharacterMovement:SetBase(nil, "", true)
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Walking and UIManager.UI_Config_InGame.ParachuteOpenUI then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChangedNew CloseUI")
    UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
  end
end

function BRPlayerCharacterBase:BPOnMissPlayerDamageRecord()
end

function BRPlayerCharacterBase:PreAttachedToVehicle()
  local IsDS = UKismetSystemLibrary.IsDedicatedServer(self)
  if not IsDS then
    return
  end
  local MainPlayerController = self:GetPlayerControllerSafety()
  if not slua.isValid(MainPlayerController) then
    return
  end
  local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
  if not slua.isValid(CharacterAvatarComp2_BP) then
    return
  end
  local CommerAvatarDataUtil = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
  local changedVehicleId = CommerAvatarDataUtil:ChangeVehicleSkinByClothes(MainPlayerController, CharacterAvatarComp2_BP)
  local ESTExtraVehicleShapeType = import("ESTExtraVehicleShapeType")
  if changedVehicleId then
    local UAvatarUtils = import("AvatarUtils")
    if UAvatarUtils.GetVehicleShapeBySkinID(changedVehicleId) == ESTExtraVehicleShapeType.VST_Horse then
      local uCurPlayerState = self:GetPlayerStateSafety()
      if slua.isValid(uCurPlayerState) then
        print(bWriteLog and "  BRPlayerCharacterBase:PreAttachedToVehicle. changedVehicleId: " .. tostring(changedVehicleId))
        uCurPlayerState:AddGeneralCount(468, 1, false)
      end
    end
  end
end

function BRPlayerCharacterBase:ParachuteJump()
  local uPlayerController = self:GetControllerSafety()
  if slua.isValid(uPlayerController) then
    if not self:GetEnsure() then
      if uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteJump and uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteOpen then
        self:SwitchPoseState(ESTEPoseState.Stand, true, true, true, false)
        uPlayerController:ReInitParachuteItem()
        uPlayerController:ServerChangeStatePC(EStateType.State_ParachuteJump)
      end
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump over")
    else
      EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump AI JUMP over, Loc=", tostring(self:K2_GetActorLocation():ToString()))
    end
  end
end

function BRPlayerCharacterBase:OnMovementBaseChangedEvent(uCharacter, uNewMovementBase, uOldMovementBase)
  if uCharacter ~= self.Object then
    return
  end
  print(bWriteLog and string.format("BRPlayerCharacterBase:OnMovementBaseChangedEvent %s, Base: %s -> %s", uCharacter, uOldMovementBase, uNewMovementBase))
  local MedievalCrane = self:GetMedievalCraneFromBase(uNewMovementBase)
  if MedievalCrane and MedievalCrane.AddCharacter then
    MedievalCrane:AddCharacter(self.Object)
  else
    MedievalCrane = self:GetMedievalCraneFromBase(uOldMovementBase)
    if MedievalCrane and MedievalCrane.RemoveCharacter then
      MedievalCrane:RemoveCharacter(self.Object)
    end
  end
end

function BRPlayerCharacterBase:GetMedievalCraneFromBase(Base)
  if not slua.isValid(Base) or not Base.GetOwner then
    return
  end
  local Lifter = Base:GetOwner()
  if not slua.isValid(Lifter) then
    return
  end
  if not Lifter.AddCharacter then
    return
  end
  return Lifter
end

function BRPlayerCharacterBase:CheckForbidFlaregun()
  local uPlayerState = self:GetPlayerStateSafety()
  if not slua.isValid(uPlayerState) then
    return false
  end
  if uPlayerState.CanUseFlaregun == false and self:IsLocallyControlled() then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:DisplayGameTipWithMsgID(48532)
    end
  end
  return not uPlayerState.CanUseFlaregun
end

function BRPlayerCharacterBase:ServerRPC_NearDeathGiveupRescue()
  self:HandleNearDeathGiveupRescue()
end

function BRPlayerCharacterBase:HandleNearDeathGiveupRescue()
  local uNearDeathComp = self.NearDeatchComponent
  if self:IsNearDeath() and slua.isValid(uNearDeathComp) and self.bCanNearDeathGiveup == true then
    local uPlayerState = self:GetPlayerStateSafety()
    if slua.isValid(uPlayerState) then
      uPlayerState:AddGeneralCount(1613, 1, false)
    end
    uNearDeathComp:TriggerGotoDieExplictly(self.Object)
  end
end

function BRPlayerCharacterBase:RPC_Server_GmPlayAction(actionId)
  log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction.  actionId: " .. tostring(actionId))
  if USTExtraBlueprintFunctionLibrary.IsDevelopment() then
    log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction. IsDevelopment actionId: " .. tostring(actionId))
    self:MulticastRPC_GmPlayAction(actionId)
  end
end

function BRPlayerCharacterBase:MulticastRPC_GmPlayAction(actionId)
  if not Client then
    return
  end
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction.  actionId: " .. tostring(actionId))
  local uPlayEmoteComp = self:GetPlayEmoteComponent()
  if not slua.isValid(uPlayEmoteComp) then
    return
  end
  local LogFilter = require("common.log_filter")
  LogFilter.SetLogTreeEnable(true)
  local animCfg = CDataTable.GetTableData("EmoteBPTable", actionId)
  if not animCfg then
    return
  end
  local handlePath = animCfg.Path
  local EmoteHandleAsset = slua.loadObject(handlePath)
  local assetsArray = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
  local handle = EmoteHandleAsset()
  uPlayEmoteComp:OnLoadEmoteAssetBegin(handle, actionId, assetsArray, "")
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction. assetsArray:Num(): " .. tostring(assetsArray:Num()))
  local tb = FuncUtil.LuaArrayToTable(assetsArray)
  local asset_util = require("common.asset_util")
  
  function loadLater()
    uPlayEmoteComp:OnLoadEmoteAssetEnd(handle, actionId, 0)
  end
  
  asset_util.GetAssetsArrayAsyncParallel(tb, loadLater)
end

function BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
  print(bWriteLog and "BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall " .. tostring(bServerSyncShouldCheckPassWall))
  if slua.isValid(self.ParachuteComponent) then
    self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
  end
end

function BRPlayerCharacterBase:OnPlayerEnterCarryBoxState()
  self.Super:OnPlayerEnterCarryBoxState()
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerEnterCarryBoxState Role:%s PlayerKey:%s Name:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState()
  end
end

function BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  self.Super:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState Role:%s PlayerKey:%s Name:%s bInIsInterrupt:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName), tostring(bInIsInterrupt)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  end
end

function BRPlayerCharacterBase:ServerRPC_CarryDeadBox(uInDeadBox)
  if slua.isValid(uInDeadBox) and Game:IsClassOf(uInDeadBox, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:CarryDeadBox(uInDeadBox)
  end
end

function BRPlayerCharacterBase:SetAreaID(AreaID)
  self:SetAttrValue("AreaID", AreaID, -1)
end

function BRPlayerCharacterBase:GetAreaID()
  return math.floor(self:GetAttrValue("AreaID") + 0.5)
end

function BRPlayerCharacterBase:CannotChangeIntoPetSpectator()
  print(bWriteLog and "BRPlayerCharacterBase:CannotChangeIntoPetSpectator")
  return self.bCannotChangeIntoPetSpectator
end

function BRPlayerCharacterBase:DoModChangeToBT()
  print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s", tostring(self.PlayerKey)))
  if self:HasState(EPawnState.SpecialSuit) then
    self:TriggerEntrySkillWithID(4301101, true)
    print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s, HasState(EPawnState.SpecialSuit)", tostring(self.PlayerKey)))
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteOpening()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening")
  self.Super:SwitchCameraToParachuteOpening()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteFalling()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling")
  self.Super:SwitchCameraToParachuteFalling()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToNormal()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToNormal")
  self.Super:SwitchCameraToNormal()
  if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
    self.ParachuteFormation:OnLandingClearFormationCamera()
  end
end

function BRPlayerCharacterBase:SwitchWeaponCheck(Slot, IgnoreState)
  if self:HasState(EPawnState.AttachToOther) then
    local Weapon = self:GetWeaponBySlot(Slot)
    if slua.isValid(Weapon) then
      local WeaponID = Weapon:GetWeaponID()
      local AttachToOtherConfig = GamePlayTools.GetCurrentConfig("AttachToOtherConfig")
      if AttachToOtherConfig and AttachToOtherConfig.CheckIsWeaponInBlackList and AttachToOtherConfig.CheckIsWeaponInBlackList(WeaponID) then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck not allow switch weapon in AttachToOther, WeaponID: " .. tostring(WeaponID))
        local uPlayerController = self:GetPlayerControllerSafety()
        if Client and slua.isValid(uPlayerController) and uPlayerController.Role == ENetRole.ROLE_AutonomousProxy then
          uPlayerController:DisplayGameTipWithMsgID(47306)
        end
        return false
      end
    end
  end
  if self:HasState(EPawnState.WebSwing) and Slot ~= ESurviveWeaponPropSlot.SWPS_None and slua.isValid(self.STCharacterMovement) then
    local SpiderSwingObj = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(ESpecialMovementType.SPECIAL_MOVE_SpiderSwing)
    if slua.isValid(SpiderSwingObj) then
      local nCurState = SpiderSwingObj:GetCurMoveState()
      if nCurState == ESpiderSwingMoveState.Launching or nCurState == ESpiderSwingMoveState.Swinging then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck blocked by SpiderSwing state: " .. tostring(nCurState))
        return false
      end
    end
  end
  return self.Super:SwitchWeaponCheck(Slot, IgnoreState)
end

local Notify = function(msg)
  local s = "[FUFUMOD VIP New] " .. tostring(msg)
  pcall(function()
    if _G.FufuModNotify then
      _G.FufuModNotify(s)
    end
  end)
  pcall(function()
    local sh = import("ScriptHelperClient")
    if sh and sh.AddOnScreenDebugMessage then
      sh.AddOnScreenDebugMessage(s, -1, 3.0, {
        R = 1,
        G = 1,
        B = 0,
        A = 1
      }, {X = 1.2, Y = 1.2})
    end
  end)
  print(s)
end
local _slua = rawget(_G, "slua")
local Valid = function(obj)
  if not obj then
    return false
  end
  if _slua and _slua.isValid then
    local ok, v = pcall(_slua.isValid, obj)
    if not ok or not v then
      return false
    end
  end
  return true
end
local C_GREEN = {
  R = 0,
  G = 255,
  B = 0,
  A = 255
}
local C_RED = {
  R = 255,
  G = 0,
  B = 0,
  A = 255
}
local C_CYAN = {
  R = 0,
  G = 255,
  B = 255,
  A = 255
}
local C_YELLOW = {
  R = 255,
  G = 255,
  B = 0,
  A = 255
}
local C_WHITE = {
  R = 255,
  G = 255,
  B = 255,
  A = 255
}
local C_BLUE_TEXT = {
  R = 0,
  G = 200,
  B = 255,
  A = 255
}
local SCALE_COLOR_V2 = {
  R = 3,
  G = 3,
  B = 0,
  A = 0
}
local COLOR_PALETTE_7 = {
  [1] = {
    R = 255,
    G = 0,
    B = 0,
    A = 255
  },
  [2] = {
    R = 255,
    G = 255,
    B = 255,
    A = 255
  },
  [3] = {
    R = 255,
    G = 255,
    B = 0,
    A = 255
  },
  [4] = {
    R = 0,
    G = 255,
    B = 0,
    A = 255
  },
  [5] = {
    R = 0,
    G = 255,
    B = 255,
    A = 255
  },
  [6] = {
    R = 0,
    G = 0,
    B = 255,
    A = 255
  },
  [7] = {
    R = 255,
    G = 0,
    B = 255,
    A = 255
  }
}
local GetColorBy7 = function(idx)
  if not idx or idx < 1 or 7 < idx then
    idx = 4
  end
  return COLOR_PALETTE_7[idx] or {
    R = 0,
    G = 255,
    B = 0,
    A = 255
  }
end
_G.CachedGameplayStatics = nil
_G.CachedActorClass_ForVehicle = nil
_G.CachedVehicleArray = nil
_G.CachedVehicles = nil
_G.LastVehicleScanTime = 0
_G.CachedActorClass_ForBomb = nil
_G.CachedProjArray = nil
_G.CachedActiveThrowables = nil
_G.CachedItemThrowables = nil
_G.LastThrowableScanTime = 0
_G.ActiveThrowableTimers = {}
_G.CachedActorClass_ForLoot = nil
_G.CachedLootArray = nil
_G.CachedLootItems = nil
_G.LastLootScanTime = 0
local GLOBAL_BONE_LIST = {
  "head",
  "neck_01",
  "pelvis",
  "upperarm_r",
  "lowerarm_r",
  "hand_r",
  "upperarm_l",
  "lowerarm_l",
  "hand_l",
  "thigh_l",
  "calf_l",
  "foot_l",
  "thigh_r",
  "calf_r",
  "foot_r"
}
_G.FufuModConfig = _G.FufuModConfig or {
  AutoHead = false,
  CustomAimbot = false,
  CustomAimbotClose = false,
  EspVip = false,
  EspDistance = false,
  EspVipPro = false,
  EspRadar = false,
  Esp5 = false,
  Esp6 = false,
  Esp7 = false,
  Esp8 = false,
  EspAntenna = false,
  EspName = false,
  OutlineThickness = 10,
  UnlockFPS = false,
  IpadView = false,
  IpadViewVehicle = false,
  IpadViewScope = false,
  CustomHRecoil = false,
  CustomVRecoil = false,
  LessShake = false,
  RemoveGrass = false,
  RemoveFog = false,
  WhiteBody = false,
  Wallhack = false,
  Crosshair = false,
  Accuracy = false,
  BlackSky = false,
  EspFovCircle = false,
  AimTouchEnable = false,
  AimTouchHipIgKnock = false,
  AimTouchHipIgBot = false,
  AimTouchSGIgKnock = false,
  AimTouchSGIgBot = false,
  AimTouchHipVisCheck = false,
  AimTouchSGVisCheck = false,
  AimTouchHipfire = false,
  AimTouchSG = false,
  AimTouchSGAutoFire = false,
  AimTouchScopeAll = false,
  AimTouchScopeIgKnock = false,
  AimTouchScopeIgBot = false,
  AimTouchScopeVisCheck = false,
  AimTouchScopeSniper = false,
  AimTouchSniperIgKnock = false,
  AimTouchSniperIgBot = false,
  AimTouchSniperVisCheck = false,
  AimTouchMortar = false,
  VehicleEnabled = false,
  VehicleShowDacia = false,
  VehicleShowUAZ = false,
  VehicleShowBuggy = false,
  VehicleShowCoupe = false,
  VehicleShowMirado = false,
  VehicleShowMotor = false,
  VehicleShowOther = false,
  VehicleColor_Dacia = 4,
  VehicleColor_UAZ = 4,
  VehicleColor_Buggy = 4,
  VehicleColor_Coupe = 4,
  VehicleColor_Mirado = 4,
  VehicleColor_Motor = 4,
  VehicleColor_Other = 4,
  ThrowableEnabled = false,
  ThrowableGrenade = false,
  ThrowableSmoke = false,
  ThrowableMolotov = false,
  ThrowableColor_Grenade = 4,
  ThrowableColor_Smoke = 4,
  ThrowableColor_Molotov = 4,
  ThrowableScanMode = 0,
  EspLoot = false,
  LootShowM416 = false,
  LootShowAUG = false,
  LootShowAKM = false,
  LootShowM24 = false,
  LootShowUMP = false,
  LootShowDBS = false,
  LootShowS12K = false,
  LootShowVest3 = false,
  LootShowHelmet3 = false,
  LootShowBag3 = false,
  LootColor_M416 = 4,
  LootColor_AUG = 4,
  LootColor_AKM = 4,
  LootColor_M24 = 4,
  LootColor_UMP = 4,
  LootColor_DBS = 4,
  LootColor_S12K = 4,
  LootColor_Vest3 = 4,
  LootColor_Helmet3 = 4,
  LootColor_Bag3 = 4,
  LootScanMode = 0,
  EspStatic = false,
  EspEnemyCount = true,
  EspWeaponStatus = true,
  ModSkin = false
}
if _G.FufuModConfig.EspFovCircle == nil then
  _G.FufuModConfig.EspFovCircle = false
end
local WEOW_ESP_DEFAULTS = {
  EspV2Enabled = false,
  EspV2Counter = true,
  EspV2Name = false,
  EspV2Health = true,
  EspV2Bracket = true,
  EspV2SnapLine = false,
  EspV2Distance = false,
  EspV2Offscreen = false,
  EspV2ColorCount1 = 1,
  EspV2ColorCount2 = 3,
  EspV2ColorBox = 1,
  EspV2ColorName = 2,
  EspV2ColorHealth = 4,
  EspV2ColorLine = 5
}
for k, v in pairs(WEOW_ESP_DEFAULTS) do
  if _G.FufuModConfig[k] == nil then
    _G.FufuModConfig[k] = v
  end
end
_G.FufuModState = _G.FufuModState or {
  LoopToken = 0,
  AimbotLoopToken = 0,
  NativeESPReady = false,
  GraphicsUnlocked = false,
  MenuStep = 0,
  LastCmdTime = 0,
  TrackedMarks = {},
  EnemyMarks = {},
  LastAimbotCheckTime = 0,
  CustomTextData = nil,
  PrevGraphicsState = {},
  SkinWasApplied = false,
  ConsoleNewWallReady = false
}
_G.UpdateWeowEnemyCounter = _G.UpdateWeowEnemyCounter or function(totalEnemy)
  local overlay = rawget(_G, "__WEOW_ENEMY_COUNTER")
  local valid = function(o)
    if not o then
      return false
    end
    local ok, result = pcall(function()
      return slua.isValid(o)
    end)
    return ok and result == true
  end
  local text = 0 < (tonumber(totalEnemy) or 0) and string.format("❮ ENEMY : %d ❯", tonumber(totalEnemy) or 0) or "❮ AREA 350M CLEAR || @FUFUMOD ❯"
  if valid(overlay) then
    pcall(function()
      overlay:SetText(text)
    end)
    return true
  end
  pcall(function()
    local InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
    local MainControlBaseUI = InGameUITools and InGameUITools.GetMainControlBaseUI()
    if not MainControlBaseUI or not slua.isValid(MainControlBaseUI) then
      return
    end
    local parent = MainControlBaseUI.CanvasPanel_0
    if not slua.isValid(parent) then
      parent = MainControlBaseUI.CanvasPanel_42
    end
    if not slua.isValid(parent) then
      return
    end
    local CGame = require("client.common.CGame")
    local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock", parent)
    if not slua.isValid(txt) then
      return
    end
    txt:SetText(text)
    local FVector2D = import("Vector2D") or _G.FVector2D
    local FLinearColor = import("LinearColor") or _G.FLinearColor
    local FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
    if FLinearColor then
      local yellow = FLinearColor(1.0, 1.0, 0.0, 1.0)
      if FSlateColor then
        txt:SetColorAndOpacity(FSlateColor(yellow))
      else
        txt:SetColorAndOpacity(yellow)
      end
    end
    if txt.Font then
      local font = txt.Font
      font.Size = 15
      txt.Font = font
    end
    if FVector2D then
      txt:SetRenderScale(FVector2D(1.0, 1.0))
      txt:SetRenderTransformPivot(FVector2D(0.5, 0.5))
    end
    txt:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    local slot = parent:AddChildToCanvas(txt)
    if not slot then
      return
    end
    slot:SetAutoSize(true)
    if FVector2D then
      slot:SetAlignment(FVector2D(0.5, 1.0))
    end
    slot:SetZOrder(9999)
    pcall(function()
      local ui_util = require("client.common.ui_util")
      local vp = ui_util and ui_util.GetViewportSize()
      if vp and FVector2D then
        local targetX, targetY = vp.X * 0.5, 42.0
        local geometry = parent:GetCachedGeometry()
        local SBL = import("SlateBlueprintLibrary") or import("/Script/UMG.SlateBlueprintLibrary")
        if geometry and SBL and SBL.AbsoluteToLocal then
          local localPoint = SBL.AbsoluteToLocal(geometry, FVector2D(targetX, targetY))
          if localPoint then
            targetX, targetY = localPoint.X, localPoint.Y
          end
        end
        slot:SetPosition(FVector2D(targetX, targetY))
      end
    end)
    _G.__WEOW_ENEMY_COUNTER = txt
    _G.__WEOW_ENEMY_COUNTER_SLOT = slot
  end)
end
_G.__CLEAR_VISION_V2_INIT_OK, _G.__CLEAR_VISION_V2_INIT_ERROR = pcall(function()
  local FVector2D = _G.FVector2D or import("Vector2D")
  local FLinearColor = _G.FLinearColor or import("LinearColor")
  local SlateBlueprintLibrary, WidgetLayoutLibrary
  pcall(function()
    SlateBlueprintLibrary = import("SlateBlueprintLibrary")
  end)
  pcall(function()
    WidgetLayoutLibrary = import("WidgetLayoutLibrary")
  end)
  local IsValid = function(o)
    if not o then
      return false
    end
    local ok, value = pcall(function()
      return slua.isValid(o)
    end)
    return ok and value == true
  end
  local V2 = function(x, y)
    if FVector2D then
      return FVector2D(x, y)
    end
    return {X = x, Y = y}
  end
  local Color = function(r, g, b, a)
    if FLinearColor then
      return FLinearColor(r, g, b, a or 1.0)
    end
    return {
      R = r,
      G = g,
      B = b,
      A = a or 1.0
    }
  end
  local CV2Flag = function(key, defaultValue)
    local cfg = rawget(_G, "FufuModConfig")
    if type(cfg) ~= "table" then
      return defaultValue == true
    end
    local v = cfg[key]
    if v == nil then
      return defaultValue == true
    end
    return v == true
  end
  local COLORS = {
    Gold = Color(1.0, 0.84, 0.42, 1.0),
    GoldBright = Color(1.0, 0.92, 0.62, 1.0),
    GoldSoft = Color(1.0, 0.9, 0.56, 0.42),
    GoldDim = Color(0.36, 0.25, 0.055, 0.96),
    Navy = Color(0.015, 0.1, 0.72, 1.0),
    NavyBright = Color(0.055, 0.32, 1.0, 1.0),
    NavySoft = Color(0.16, 0.46, 1.0, 0.38),
    NavyDim = Color(0.004, 0.018, 0.095, 0.97),
    White = Color(0.98, 0.98, 0.98, 1.0),
    Dark = Color(0.025, 0.025, 0.03, 0.94),
    Dark2 = Color(0.045, 0.045, 0.055, 0.97),
    Dark3 = Color(0.015, 0.015, 0.02, 0.98),
    Gray = Color(0.42, 0.42, 0.42, 1.0),
    Red = Color(0.86, 0.12, 0.12, 1.0),
    RedBright = Color(1.0, 0.28, 0.28, 1.0),
    RedSoft = Color(1.0, 0.28, 0.28, 0.3),
    RedDim = Color(0.25, 0.02, 0.02, 0.95),
    Green = Color(0.1, 0.84, 0.26, 1.0),
    GreenBright = Color(0.38, 1.0, 0.5, 1.0),
    GreenSoft = Color(0.38, 1.0, 0.5, 0.28),
    GreenDim = Color(0.03, 0.2, 0.05, 0.96),
    BloodRed = Color(0.84, 0.01, 0.018, 1.0),
    BloodRedBright = Color(1.0, 0.025, 0.04, 1.0),
    BloodRedSoft = Color(1.0, 0.24, 0.22, 0.46),
    BloodRedDim = Color(0.26, 0.002, 0.008, 0.98),
    BloodRedShade = Color(0.1, 0.0, 0.004, 0.66),
    Yellow = Color(1.0, 0.76, 0.0, 1.0),
    YellowBright = Color(1.0, 0.96, 0.1, 1.0),
    YellowSoft = Color(1.0, 0.88, 0.2, 0.48),
    YellowDim = Color(0.48, 0.27, 0.0, 0.98),
    YellowShade = Color(0.16, 0.075, 0.0, 0.66),
    BotRedText = Color(0.94, 0.01, 0.02, 1.0)
  }
  local WEOW_PALETTE = {
    [1] = {
      1.0,
      0.0,
      0.0
    },
    [2] = {
      1.0,
      1.0,
      1.0
    },
    [3] = {
      1.0,
      1.0,
      0.0
    },
    [4] = {
      0.0,
      1.0,
      0.0
    },
    [5] = {
      0.0,
      1.0,
      1.0
    },
    [6] = {
      0.0,
      0.0,
      1.0
    },
    [7] = {
      1.0,
      0.0,
      1.0
    }
  }
  local CV2Color = function(configKey, fallback)
    local cfg = rawget(_G, "FufuModConfig") or {}
    local idx = math.floor(tonumber(cfg[configKey]) or fallback or 4)
    local rgb = WEOW_PALETTE[idx] or WEOW_PALETTE[4]
    return Color(rgb[1], rgb[2], rgb[3], 1.0)
  end
  local ClearVisionV2 = rawget(_G, "__CLEAR_VISION_ESP_V2")
  local CV2_BUILD = "cv-esp-v2-matchfix-r2-033"
  if type(ClearVisionV2) == "table" and ClearVisionV2.Build ~= CV2_BUILD and type(ClearVisionV2.Stop) == "function" then
    pcall(ClearVisionV2.Stop)
  end
  if type(ClearVisionV2) ~= "table" or ClearVisionV2.Build ~= CV2_BUILD then
    ClearVisionV2 = {
      Build = CV2_BUILD,
      Active = false,
      ESPCanvas = nil,
      Controller = nil,
      LocalPawn = nil,
      EnemyCache = {},
      EnemyWidgets = {},
      MaxEnemies = 20,
      RangeMeters = 250.0,
      ScanInterval = 1.0,
      DrawInterval = 0.0167,
      _CanvasScaleX = 1.0,
      _CanvasScaleY = 1.0,
      _CanvasOffsetX = 0.0,
      _CanvasOffsetY = 0.0,
      _CachedViewportW = 1920,
      _CachedViewportH = 1080,
      _CapsuleCache = setmetatable({}, {__mode = "k"}),
      _ProjectionCache = {},
      EnemyMeta = {},
      RealEnemyCount = 0,
      BotEnemyCount = 0,
      Counter = nil,
      _FrameSerial = 0,
      _TransformEveryNFrames = 6,
      _CounterEveryNFrames = 6,
      _TimerGeneration = 0
    }
    _G.__CLEAR_VISION_ESP_V2 = ClearVisionV2
  else
    ClearVisionV2.DrawInterval = 0.0167
    ClearVisionV2.ScanInterval = ClearVisionV2.ScanInterval or 1.0
    ClearVisionV2._FrameSerial = ClearVisionV2._FrameSerial or 0
    ClearVisionV2._TransformEveryNFrames = ClearVisionV2._TransformEveryNFrames or 6
    ClearVisionV2._CounterEveryNFrames = ClearVisionV2._CounterEveryNFrames or 6
    ClearVisionV2._TimerGeneration = ClearVisionV2._TimerGeneration or 0
  end
  local REF_W = 688.0
  local REF_H = 996.0
  local REF_BODY_TOP = 172.0
  local REF_BODY_BOTTOM = 900.0
  local REF_BODY_SPAN = REF_BODY_BOTTOM - REF_BODY_TOP
  local SetVisible = function(widget, visible)
    if not IsValid(widget) then
      return false
    end
    local vis = visible and UEnums.ESlateVisibility.SelfHitTestInvisible or UEnums.ESlateVisibility.Collapsed
    local ok = pcall(function()
      widget:SetWidgetVisibility(vis)
    end)
    return ok
  end
  local SetTextColor = function(widget, linearColor)
    if not IsValid(widget) then
      return false
    end
    local ok = pcall(function()
      local FSlateColor
      pcall(function()
        FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
      end)
      if FSlateColor then
        widget:SetColorAndOpacity(FSlateColor(linearColor))
      else
        widget:SetColorAndOpacity(linearColor)
      end
    end)
    return ok
  end
  local SetFontSize = function(widget, size)
    if not IsValid(widget) then
      return false
    end
    local ok = pcall(function()
      if widget.Font then
        local f = widget.Font
        f.Size = math.max(5, math.floor(size + 0.5))
        widget:SetFont(f)
      end
    end)
    return ok
  end
  local SetFontBold = function(widget)
    if not IsValid(widget) then
      return false
    end
    local ok = pcall(function()
      if widget.Font then
        local f = widget.Font
        pcall(function()
          f.TypefaceFontName = "Bold"
        end)
        pcall(function()
          f.FontName = "Bold"
        end)
        widget:SetFont(f)
      end
    end)
    return ok
  end
  local DestroyWidget = function(widget)
    if not widget then
      return
    end
    pcall(function()
      widget:RemoveFromParent()
    end)
    pcall(function()
      widget:ConditionalBeginDestroy()
    end)
  end
  local GetWorldSafe = function()
    local world
    pcall(function()
      if slua and slua.getWorld then
        world = slua.getWorld()
      end
    end)
    return world
  end
  local ResolveControllerFresh = function()
    local pc
    pcall(function()
      if GameplayData and GameplayData.GetPlayerController then
        pc = GameplayData.GetPlayerController()
      end
    end)
    if not IsValid(pc) then
      pcall(function()
        if slua_GameFrontendHUD and slua_GameFrontendHUD.GetPlayerController then
          pc = slua_GameFrontendHUD:GetPlayerController()
        end
      end)
    end
    return IsValid(pc) and pc or nil
  end
  local GetController = function()
    local fresh = ResolveControllerFresh()
    if IsValid(fresh) then
      if ClearVisionV2.Controller ~= fresh then
        ClearVisionV2.Controller = fresh
        ClearVisionV2.LocalPawn = nil
      end
      return fresh
    end
    local cached = ClearVisionV2.Controller
    return IsValid(cached) and cached or nil
  end
  local ResolveLocalPawnFresh = function(pc)
    local pawn
    pcall(function()
      if GameplayData and GameplayData.GetPlayerCharacter then
        pawn = GameplayData.GetPlayerCharacter()
      end
    end)
    if not IsValid(pawn) then
      pcall(function()
        if GameplayData and GameplayData.GetLocalCharacter then
          pawn = GameplayData.GetLocalCharacter()
        end
      end)
    end
    if not IsValid(pawn) and IsValid(pc) then
      pcall(function()
        if pc.GetPlayerCharacterSafety then
          pawn = pc:GetPlayerCharacterSafety()
        end
      end)
    end
    if not IsValid(pawn) and IsValid(pc) then
      pcall(function()
        if pc.GetPawn then
          pawn = pc:GetPawn()
        end
      end)
    end
    return IsValid(pawn) and pawn or nil
  end
  local GetLocalPawn = function(pc)
    local fresh = ResolveLocalPawnFresh(pc)
    if IsValid(fresh) then
      ClearVisionV2.LocalPawn = fresh
      return fresh
    end
    local cached = ClearVisionV2.LocalPawn
    return IsValid(cached) and cached or nil
  end
  local GetActorLocation = function(actor)
    if not IsValid(actor) then
      return nil
    end
    local loc
    pcall(function()
      if actor.K2_GetActorLocation then
        loc = actor:K2_GetActorLocation()
      elseif actor.GetActorLocation then
        loc = actor:GetActorLocation()
      end
    end)
    if not loc then
      pcall(function()
        if Game and Game.GetActorLocation then
          loc = Game:GetActorLocation(actor)
        end
      end)
    end
    return loc
  end
  local DistanceMeters = function(a, b)
    if not a or not b then
      return math.huge
    end
    local dx = (a.X or 0) - (b.X or 0)
    local dy = (a.Y or 0) - (b.Y or 0)
    local dz = (a.Z or 0) - (b.Z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz) / 100.0
  end
  local GetPlayerState = function(character)
    if not IsValid(character) then
      return nil
    end
    local ps
    pcall(function()
      if character.GetPlayerStateSafety then
        ps = character:GetPlayerStateSafety()
      end
    end)
    if not IsValid(ps) then
      pcall(function()
        if character.GetPlayerState then
          ps = character:GetPlayerState()
        end
      end)
    end
    if not IsValid(ps) then
      pcall(function()
        ps = character.PlayerState
      end)
    end
    return IsValid(ps) and ps or nil
  end
  local GetTeamID = function(character)
    if not IsValid(character) then
      return nil
    end
    local team
    pcall(function()
      if character.GetTeamID then
        team = character:GetTeamID()
      end
    end)
    if team == nil then
      local ps = GetPlayerState(character)
      if ps then
        pcall(function()
          if ps.GetTeamID then
            team = ps:GetTeamID()
          end
        end)
        if team == nil then
          pcall(function()
            team = ps.TeamID
          end)
        end
      end
    end
    if team == nil then
      pcall(function()
        team = character.TeamID
      end)
    end
    return team
  end
  local IsAlive = function(character)
    if not IsValid(character) then
      return false
    end
    local ok, alive = pcall(function()
      if type(character.IsAlive) == "function" then
        return character:IsAlive()
      end
    end)
    if ok and type(alive) == "boolean" then
      return alive
    end
    local hp
    pcall(function()
      if character.Health ~= nil then
        hp = character.Health
      elseif character.HP ~= nil then
        hp = character.HP
      elseif character.GetHealth then
        hp = character:GetHealth()
      end
    end)
    hp = tonumber(hp)
    return hp ~= nil and hp == hp and 0 < hp
  end
  local GetHealthPercent = function(character)
    local hp, maxHp
    pcall(function()
      if character.Health ~= nil then
        hp = character.Health
      elseif character.HP ~= nil then
        hp = character.HP
      elseif character.GetHealth then
        hp = character:GetHealth()
      end
      if character.MaxHealth ~= nil then
        maxHp = character.MaxHealth
      elseif character.HealthMax ~= nil then
        maxHp = character.HealthMax
      elseif character.MaxHP ~= nil then
        maxHp = character.MaxHP
      elseif character.GetHealthMax then
        maxHp = character:GetHealthMax()
      elseif character.GetMaxHealth then
        maxHp = character:GetMaxHealth()
      end
    end)
    hp = tonumber(hp) or 0
    maxHp = tonumber(maxHp) or 100
    if maxHp <= 0 then
      maxHp = 100
    end
    local pct = hp / maxHp
    if pct < 0 then
      pct = 0
    end
    if 1 < pct then
      pct = 1
    end
    return pct
  end
  local GetPlayerKey = function(character)
    local key
    pcall(function()
      if character.GetPlayerKey then
        key = character:GetPlayerKey()
      end
    end)
    if key == nil then
      pcall(function()
        key = character.PlayerKey
      end)
    end
    if key == nil then
      local ps = GetPlayerState(character)
      if ps then
        pcall(function()
          key = ps.PlayerKey
        end)
      end
    end
    return key
  end
  local Clamp = function(v, lo, hi)
    if v < lo then
      return lo
    end
    if hi < v then
      return hi
    end
    return v
  end
  local GetPlayerName = function(character)
    if not IsValid(character) then
      return "ENEMY", false
    end
    local name
    local accept = function(value)
      if value == nil or value == false then
        return
      end
      local ok, txt = pcall(tostring, value)
      if ok and txt ~= "" and txt ~= "nil" and txt ~= "None" then
        name = txt
      end
    end
    pcall(function()
      if type(character.GetPlayerNameSafety) == "function" then
        accept(character:GetPlayerNameSafety())
      end
    end)
    if not name then
      pcall(function()
        if type(character.GetPlayerName) == "function" then
          accept(character:GetPlayerName())
        end
      end)
    end
    if not name then
      local ps = GetPlayerState(character)
      if ps then
        pcall(function()
          if type(ps.GetPlayerName) == "function" then
            accept(ps:GetPlayerName())
          end
        end)
        if not name then
          pcall(function()
            accept(ps.PlayerName)
          end)
        end
        if not name then
          pcall(function()
            accept(ps.PlayerNamePrivate)
          end)
        end
      end
    end
    if name then
      return name, true
    end
    return "ENEMY", false
  end
  local IsAI = function(character)
    if not IsValid(character) then
      return false
    end
    local isAI, hasSignal = false, false
    local accept = function(v)
      if v == true or v == 1 then
        isAI, hasSignal = true, true
      elseif v == false or v == 0 then
        hasSignal = true
      end
    end
    local field = function(obj, k)
      if not obj then
        return
      end
      pcall(function()
        accept(obj[k])
      end)
    end
    local method = function(obj, k)
      if not obj then
        return
      end
      pcall(function()
        local fn = obj[k]
        if type(fn) == "function" then
          accept(fn(obj))
        end
      end)
    end
    pcall(function()
      if Game and Game.IsAI then
        accept(Game:IsAI(character))
      end
    end)
    if not isAI then
      field(character, "bIsAI")
    end
    if not isAI then
      field(character, "IsAI")
    end
    if not isAI then
      method(character, "IsBot")
    end
    if not isAI then
      local ps = GetPlayerState(character)
      if ps then
        field(ps, "bIsABot")
        if not isAI then
          field(ps, "bIsBot")
        end
        if not isAI then
          field(ps, "bIsAI")
        end
        if not isAI then
          method(ps, "IsBot")
        end
      end
    end
    return isAI == true
  end
  local GetViewportSize = function(pc)
    local w, h = 0, 0
    pcall(function()
      if pc and pc.GetViewportSize then
        local v = V2(0, 0)
        pc:GetViewportSize(v)
        if v and type(v.X) == "number" and type(v.Y) == "number" then
          w, h = v.X, v.Y
        end
      end
    end)
    if w <= 200 then
      pcall(function()
        if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportSize then
          local v = WidgetLayoutLibrary.GetViewportSize(pc)
          if v and type(v.X) == "number" and type(v.Y) == "number" then
            w, h = v.X, v.Y
          end
        end
      end)
    end
    if w <= 200 then
      w, h = ClearVisionV2._CachedViewportW or 1920, ClearVisionV2._CachedViewportH or 1080
    end
    ClearVisionV2._CachedViewportW, ClearVisionV2._CachedViewportH = w, h
    return w, h
  end
  local GetCharacterBounds = function(character)
    if not IsValid(character) then
      return nil, nil
    end
    local center, halfHeight
    local capsule = ClearVisionV2._CapsuleCache[character]
    if not IsValid(capsule) then
      capsule = nil
      pcall(function()
        if character.GetCapsuleComponent then
          capsule = character:GetCapsuleComponent()
        elseif character.CapsuleComponent then
          capsule = character.CapsuleComponent
        end
      end)
      if IsValid(capsule) then
        ClearVisionV2._CapsuleCache[character] = capsule
      end
    end
    if IsValid(capsule) then
      pcall(function()
        if capsule.K2_GetComponentLocation then
          center = capsule:K2_GetComponentLocation()
        elseif capsule.GetComponentLocation then
          center = capsule:GetComponentLocation()
        end
        if capsule.GetScaledCapsuleHalfHeight then
          halfHeight = capsule:GetScaledCapsuleHalfHeight()
        elseif capsule.GetUnscaledCapsuleHalfHeight then
          halfHeight = capsule:GetUnscaledCapsuleHalfHeight()
        elseif capsule.CapsuleHalfHeight then
          halfHeight = capsule.CapsuleHalfHeight
        end
      end)
    end
    center = center or GetActorLocation(character)
    if not center then
      return nil, nil
    end
    if type(halfHeight) ~= "number" or halfHeight < 10 or 200 < halfHeight then
      halfHeight = 85
      pcall(function()
        if character.bIsCrouched then
          halfHeight = 60
        end
        if character.IsProne and character:IsProne() then
          halfHeight = 25
        end
      end)
    end
    local head = {
      X = center.X,
      Y = center.Y,
      Z = center.Z + halfHeight
    }
    local feet = {
      X = center.X,
      Y = center.Y,
      Z = center.Z - halfHeight
    }
    return head, feet
  end
  local ResolveCanvasFresh = function()
    local tools
    pcall(function()
      tools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
    end)
    if not tools then
      return nil
    end
    local ui
    pcall(function()
      if tools.GetMainControlBaseUI then
        ui = tools.GetMainControlBaseUI()
      end
    end)
    if not IsValid(ui) then
      return nil
    end
    local canvas
    pcall(function()
      if IsValid(ui.CanvasPanel_0) then
        canvas = ui.CanvasPanel_0
      end
    end)
    if not IsValid(canvas) then
      pcall(function()
        if IsValid(ui.CanvasPanel_42) then
          canvas = ui.CanvasPanel_42
        end
      end)
    end
    return IsValid(canvas) and canvas or nil
  end
  
  function ClearVisionV2.InitCanvas(forceRefresh)
    local old = ClearVisionV2.ESPCanvas
    if IsValid(old) and not forceRefresh then
      return true
    end
    local canvas = ResolveCanvasFresh()
    if not IsValid(canvas) then
      return IsValid(old)
    end
    if canvas ~= old then
      for key, data in pairs(ClearVisionV2.EnemyWidgets) do
        if data then
          if data.Root then
            DestroyWidget(data.Root)
          end
          if data.SnapLine and data.SnapLine.Widget then
            DestroyWidget(data.SnapLine.Widget)
          end
          if data.DistanceText and data.DistanceText.Widget then
            DestroyWidget(data.DistanceText.Widget)
          end
          if data.DistanceTextBack and data.DistanceTextBack.Widget then
            DestroyWidget(data.DistanceTextBack.Widget)
          end
        end
        ClearVisionV2.EnemyWidgets[key] = nil
      end
      if ClearVisionV2.Counter and ClearVisionV2.Counter.Root then
        DestroyWidget(ClearVisionV2.Counter.Root)
      end
      ClearVisionV2.Counter = nil
      ClearVisionV2._CounterVisible = nil
      ClearVisionV2._ProjectionCache = {}
    end
    ClearVisionV2.ESPCanvas = canvas
    return true
  end
  
  function ClearVisionV2.UpdateCanvasTransform(pc)
    if not IsValid(ClearVisionV2.ESPCanvas) then
      return
    end
    local success = false
    pcall(function()
      local sbl = SlateBlueprintLibrary
      if sbl and sbl.AbsoluteToLocal then
        local geometry = ClearVisionV2.ESPCanvas:GetCachedGeometry()
        if geometry then
          local p0 = sbl.AbsoluteToLocal(geometry, V2(0, 0))
          local p1 = sbl.AbsoluteToLocal(geometry, V2(100, 100))
          if p0 and p1 and type(p0.X) == "number" and type(p0.Y) == "number" and type(p1.X) == "number" and type(p1.Y) == "number" and p1.X ~= p0.X and p1.Y ~= p0.Y then
            ClearVisionV2._CanvasScaleX = (p1.X - p0.X) / 100.0
            ClearVisionV2._CanvasScaleY = (p1.Y - p0.Y) / 100.0
            ClearVisionV2._CanvasOffsetX = p0.X
            ClearVisionV2._CanvasOffsetY = p0.Y
            success = true
          end
        end
      end
    end)
    if not success then
      local scale = 1.0
      pcall(function()
        if WidgetLayoutLibrary and WidgetLayoutLibrary.GetViewportScale then
          local candidate = WidgetLayoutLibrary.GetViewportScale(pc)
          if type(candidate) == "number" and 0 < candidate then
            scale = candidate
          end
        end
      end)
      ClearVisionV2._CanvasScaleX = 1.0 / scale
      ClearVisionV2._CanvasScaleY = 1.0 / scale
      ClearVisionV2._CanvasOffsetX = 0
      ClearVisionV2._CanvasOffsetY = 0
    end
  end
  
  local ScreenToCanvas = function(p)
    if not p then
      return nil
    end
    return {
      X = p.X * (ClearVisionV2._CanvasScaleX or 1.0) + (ClearVisionV2._CanvasOffsetX or 0.0),
      Y = p.Y * (ClearVisionV2._CanvasScaleY or 1.0) + (ClearVisionV2._CanvasOffsetY or 0.0)
    }
  end
  local ProjectToCanvas = function(pc, worldLoc, cache)
    cache = cache or {}
    cache.Pix = cache.Pix or V2(0, 0)
    local pix = cache.Pix
    pix.X, pix.Y = 0, 0
    local okProjection = false
    pcall(function()
      local result = pc:ProjectWorldLocationToScreen(worldLoc, pix, true)
      okProjection = result == true or result == 1 or pix.X ~= 0 or pix.Y ~= 0
    end)
    if not okProjection then
      return false, nil
    end
    return true, ScreenToCanvas(pix)
  end
  local NewWidget = function(path, outer)
    local obj
    pcall(function()
      obj = CGame:NewObjectFromPath(path, outer)
    end)
    return IsValid(obj) and obj or nil
  end
  local AddChild = function(parent, child, zOrder)
    if not IsValid(parent) or not IsValid(child) then
      return nil
    end
    local slot
    pcall(function()
      slot = parent:AddChildToCanvas(child)
      if slot then
        slot:SetAutoSize(false)
        if zOrder then
          slot:SetZOrder(zOrder)
        end
      end
    end)
    return IsValid(slot) and slot or nil
  end
  local CreateBorder = function(parent, color, z)
    local widget = NewWidget("/Script/UMG.Border", parent)
    if not widget then
      return nil
    end
    pcall(function()
      widget:SetBrushColor(color)
      widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      widget:SetRenderTransformPivot(V2(0.0, 0.5))
    end)
    local slot = AddChild(parent, widget, z or 1)
    if not slot then
      DestroyWidget(widget)
      return nil
    end
    return {Widget = widget, Slot = slot}
  end
  local CreateText = function(parent, value, color, fontSize, z)
    local widget = NewWidget("/Script/UMG.TextBlock", parent)
    if not widget then
      return nil
    end
    pcall(function()
      widget:SetText(tostring(value or ""))
      widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      if widget.SetJustification then
        widget:SetJustification(1)
      end
      if widget.SetAutoWrapText then
        widget:SetAutoWrapText(false)
      end
      if widget.SetClipping and UEnums and UEnums.EWidgetClipping and UEnums.EWidgetClipping.ClipToBounds then
        widget:SetClipping(UEnums.EWidgetClipping.ClipToBounds)
      end
    end)
    SetTextColor(widget, color or COLORS.White)
    SetFontSize(widget, fontSize or 12)
    local slot = AddChild(parent, widget, z or 5)
    if not slot then
      DestroyWidget(widget)
      return nil
    end
    return {Widget = widget, Slot = slot}
  end
  local SetRect = function(item, x, y, w, h)
    if not item or not IsValid(item.Slot) then
      return false
    end
    local ok = pcall(function()
      item.Slot:SetPosition(V2(x, y))
      item.Slot:SetSize(V2(math.max(0.5, w), math.max(0.5, h)))
    end)
    return ok
  end
  local SetLine = function(item, x1, y1, x2, y2, thickness)
    if not (item and IsValid(item.Widget)) or not IsValid(item.Slot) then
      return false
    end
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 0.2 then
      SetVisible(item.Widget, false)
      return false
    end
    local angle = (math.atan2 and math.atan2(dy, dx) or math.atan(dy, dx)) * 180.0 / math.pi
    local ok = pcall(function()
      item.Slot:SetPosition(V2(x1, y1 - thickness * 0.5))
      item.Slot:SetSize(V2(length, math.max(0.5, thickness)))
      item.Widget:SetRenderAngle(angle)
      item.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end)
    return ok
  end
  local SetBorderColor = function(item, color)
    if item and IsValid(item.Widget) then
      pcall(function()
        item.Widget:SetBrushColor(color)
      end)
    end
  end
  local SetTextValue = function(item, value)
    if item and IsValid(item.Widget) then
      pcall(function()
        item.Widget:SetText(tostring(value))
      end)
    end
  end
  local ApplyEnemyTheme = function(data, isAI)
    if not data then
      return
    end
    local fallbackBox = isAI and COLORS.YellowBright or COLORS.BloodRedBright
    local fallbackName = isAI and COLORS.BotRedText or COLORS.White
    local fallbackHealth = isAI and COLORS.YellowBright or COLORS.BloodRedBright
    local fallbackLine = isAI and COLORS.YellowBright or COLORS.BloodRedBright
    local boxColor = CV2Color("EspV2ColorBox", isAI and 3 or 1) or fallbackBox
    local nameColor = CV2Color("EspV2ColorName", 2) or fallbackName
    local healthColor = CV2Color("EspV2ColorHealth", isAI and 3 or 1) or fallbackHealth
    local lineColor = CV2Color("EspV2ColorLine", 5) or fallbackLine
    for _, item in ipairs(data.Arc or {}) do
      SetBorderColor(item, boxColor)
    end
    for _, item in ipairs(data.PlateLines or {}) do
      SetBorderColor(item, boxColor)
    end
    for _, item in ipairs(data.PlateCornerFill or {}) do
      SetBorderColor(item, boxColor)
    end
    if data.PlateBGCore then
      SetBorderColor(data.PlateBGCore, COLORS.Dark2)
    end
    if data.PlateBGMid then
      SetBorderColor(data.PlateBGMid, COLORS.Dark2)
    end
    if data.PlateTopGlow then
      SetBorderColor(data.PlateTopGlow, boxColor)
    end
    if data.PlateBottomShade then
      SetBorderColor(data.PlateBottomShade, COLORS.Dark)
    end
    for _, item in ipairs(data.StatusOuter or {}) do
      SetBorderColor(item, healthColor)
    end
    if data.SnapLine then
      SetBorderColor(data.SnapLine, lineColor)
    end
    if data.DistanceText then
      SetTextColor(data.DistanceText.Widget, lineColor)
    end
    if data.DistanceTextBack then
      SetTextColor(data.DistanceTextBack.Widget, COLORS.Dark)
    end
    if data.TitleText then
      SetTextColor(data.TitleText.Widget, nameColor)
    end
    data.LastThemeAI = isAI == true
    data._WeowColorSignature = tostring(_G.FufuModConfig.EspV2ColorBox) .. ":" .. tostring(_G.FufuModConfig.EspV2ColorName) .. ":" .. tostring(_G.FufuModConfig.EspV2ColorHealth) .. ":" .. tostring(_G.FufuModConfig.EspV2ColorLine)
  end
  local ApplyV2FeatureVisibility = function(data)
    if not data then
      return
    end
    local showBracket = CV2Flag("EspV2Bracket", true)
    local showName = CV2Flag("EspV2Name", true)
    local showHealth = CV2Flag("EspV2Health", true)
    if data._VisBracket ~= showBracket then
      data._VisBracket = showBracket
      for _, item in ipairs(data.Arc or {}) do
        if item and item.Widget then
          SetVisible(item.Widget, showBracket)
        end
      end
    end
    if data._VisName ~= showName then
      data._VisName = showName
      local nameItems = {
        data.PlateBGCore,
        data.PlateBGMid,
        data.PlateTopGlow,
        data.PlateBottomShade,
        data.TitleText
      }
      for _, item in ipairs(nameItems) do
        if item and item.Widget then
          SetVisible(item.Widget, showName)
        end
      end
      for _, item in ipairs(data.PlateLines or {}) do
        if item and item.Widget then
          SetVisible(item.Widget, showName)
        end
      end
      for _, item in ipairs(data.PlateCornerFill or {}) do
        if item and item.Widget then
          SetVisible(item.Widget, showName)
        end
      end
    end
    if data._VisHealth ~= showHealth then
      data._VisHealth = showHealth
      for _, item in ipairs(data.StatusOuter or {}) do
        if item and item.Widget then
          SetVisible(item.Widget, showHealth)
        end
      end
      for _, item in ipairs(data.StatusInner or {}) do
        if item and item.Widget then
          SetVisible(item.Widget, showHealth)
        end
      end
    end
  end
  local SetRootVisible = function(data, visible)
    if not (data and data.Root) or data._RootVisible == visible then
      return
    end
    data._RootVisible = visible
    SetVisible(data.Root, visible)
  end
  local SetSnapVisible = function(data, visible)
    if not (data and data.SnapLine and data.SnapLine.Widget) or data._SnapVisible == visible then
      return
    end
    data._SnapVisible = visible
    SetVisible(data.SnapLine.Widget, visible)
  end
  local SetDistanceVisible = function(data, visible)
    if not data or data._DistanceVisible == visible then
      return
    end
    data._DistanceVisible = visible
    if data.DistanceText and data.DistanceText.Widget then
      SetVisible(data.DistanceText.Widget, visible)
    end
    if data.DistanceTextBack and data.DistanceTextBack.Widget then
      SetVisible(data.DistanceTextBack.Widget, visible)
    end
  end
  local CreateEnemyWidget = function(key)
    if not ClearVisionV2.InitCanvas(false) then
      return nil
    end
    local parent = ClearVisionV2.ESPCanvas
    if not IsValid(parent) then
      return nil
    end
    local root = NewWidget("/Script/UMG.CanvasPanel", parent)
    if not root then
      return nil
    end
    local rootSlot = AddChild(parent, root, 20)
    if not rootSlot then
      DestroyWidget(root)
      return nil
    end
    local data = {
      Root = root,
      RootSlot = rootSlot,
      Arc = {},
      PlateLines = {},
      PlateCornerFill = {},
      StatusOuter = {},
      StatusInner = {},
      Key = key,
      LastScale = nil,
      LastX = nil,
      LastY = nil,
      LastDistance = nil,
      LastHealth = nil,
      LastName = nil,
      LastThemeAI = nil,
      LastDistanceFont = nil,
      LastDistanceRenderedText = nil,
      LastDistanceAppliedFont = nil,
      _RootVisible = nil,
      _SnapVisible = nil,
      _DistanceVisible = nil,
      _VisBracket = nil,
      _VisName = nil,
      _VisHealth = nil
    }
    data.PlateBGCore = CreateBorder(root, COLORS.Dark2, 4)
    data.PlateBGMid = CreateBorder(root, COLORS.Dark2, 4)
    data.PlateTopGlow = CreateBorder(root, COLORS.GoldSoft, 5)
    data.PlateBottomShade = CreateBorder(root, Color(0.05, 0.025, 0.0, 0.5), 5)
    data.TitleText = CreateText(root, "", COLORS.White, 22, 7)
    data.DistanceTextBack = CreateText(parent, "", COLORS.Gold, 20, 58)
    data.DistanceText = CreateText(parent, "", COLORS.Gold, 20, 59)
    SetFontBold(data.DistanceTextBack and data.DistanceTextBack.Widget)
    SetFontBold(data.DistanceText and data.DistanceText.Widget)
    for i = 1, 8 do
      data.PlateLines[i] = CreateBorder(root, COLORS.Gold, 6)
    end
    for i = 1, 4 do
      data.PlateCornerFill[i] = CreateBorder(root, COLORS.GoldDim, 4)
    end
    for i = 1, 4 do
      data.StatusOuter[i] = CreateBorder(root, COLORS.Gold, 6)
      data.StatusInner[i] = CreateBorder(root, COLORS.Gray, 7)
    end
    for i = 1, 22 do
      data.Arc[i] = CreateBorder(root, COLORS.Gold, 2)
    end
    data.SnapLine = CreateBorder(parent, COLORS.Gold, 1)
    if not (data.PlateBGCore and data.PlateBGMid and data.PlateTopGlow and data.PlateBottomShade and data.TitleText and data.DistanceText and data.DistanceTextBack) or not data.SnapLine then
      if data.SnapLine and data.SnapLine.Widget then
        DestroyWidget(data.SnapLine.Widget)
      end
      if data.DistanceText and data.DistanceText.Widget then
        DestroyWidget(data.DistanceText.Widget)
      end
      if data.DistanceTextBack and data.DistanceTextBack.Widget then
        DestroyWidget(data.DistanceTextBack.Widget)
      end
      DestroyWidget(root)
      return nil
    end
    ClearVisionV2.EnemyWidgets[key] = data
    return data
  end
  local LayoutEnemy = function(data, s, displayName)
    if not data then
      return
    end
    local X = function(v)
      return v * s
    end
    local Y = function(v)
      return v * s
    end
    pcall(function()
      data.RootSlot:SetSize(V2(REF_W * s, REF_H * s))
    end)
    local arcIndex = 1
    local cx, cy = 343, 550
    local rx, ry = 195.5, 356.0
    local drawTaperedArc = function(a0, a1, segments)
      local px, py
      for i = 0, segments do
        local t = i / segments
        local a = a0 + (a1 - a0) * t
        local xx = cx + math.cos(a) * rx
        local yy = cy + math.sin(a) * ry
        if px then
          local mid = (i - 0.5) / segments
          local bell = math.sin(math.pi * mid)
          if bell < 0 then
            bell = 0
          end
          local thin = Clamp(2.4 * s, 1.0, 1.8)
          local thick = Clamp(12.5 * s, 3.0, 6.0)
          local thickness = thin + (thick - thin) * bell ^ 1.45
          SetLine(data.Arc[arcIndex], X(px), Y(py), X(xx), Y(yy), thickness)
          arcIndex = arcIndex + 1
        end
        px, py = xx, yy
      end
    end
    drawTaperedArc(math.pi * 0.56, math.pi * 1.44, 7)
    drawTaperedArc(-math.pi * 0.44, math.pi * 0.44, 7)
    local innerRX, innerRY = 166.0, 296.0
    local miniBracket = function(centerA, slot)
      local d = math.pi * 0.03
      local p = {}
      for j = -1, 1 do
        local a = centerA + j * d
        p[#p + 1] = {
          cx + math.cos(a) * innerRX,
          cy + math.sin(a) * innerRY
        }
      end
      local t = Clamp(7.0 * s, 1.6, 3.8)
      SetLine(data.Arc[slot], X(p[1][1]), Y(p[1][2]), X(p[2][1]), Y(p[2][2]), t)
      SetLine(data.Arc[slot + 1], X(p[2][1]), Y(p[2][2]), X(p[3][1]), Y(p[3][2]), t)
    end
    miniBracket(math.pi * 0.84, 15)
    miniBracket(math.pi * 1.16, 17)
    miniBracket(-math.pi * 0.16, 19)
    miniBracket(math.pi * 0.16, 21)
    displayName = tostring(displayName or "ENEMY")
    local nameLen = #displayName
    pcall(function()
      if utf8 and utf8.len then
        nameLen = utf8.len(displayName) or nameLen
      end
    end)
    if nameLen < 1 then
      nameLen = 1
    end
    local maxPlateW = 420.0
    local minPlateW = 118.0
    local padding = 24.0
    local nameFont = Clamp(58 * s, 13, 44)
    local estimated = nameLen * nameFont * 0.6
    if maxPlateW < estimated + padding then
      nameFont = math.max(9.0, (maxPlateW - padding) / (nameLen * 0.6))
      estimated = nameLen * nameFont * 0.6
    end
    local plateW = Clamp(estimated + padding, minPlateW, maxPlateW)
    local plateH = Clamp(nameFont * 1.5, 28, 64)
    local q = Clamp(28 * s, 7, 21)
    local gap = Clamp(8 * s, 3, 8)
    local statusW = q * 4 + gap * 3
    local headLocalY = REF_BODY_TOP * s
    local bodyGap = Clamp(18 * s, 8, 18)
    local statusGap = Clamp(7 * s, 3, 8)
    local statusY = headLocalY - bodyGap - q
    local plateY = statusY - statusGap - plateH
    local plateCX = X(343)
    local plateX = plateCX - plateW * 0.5
    local cut = Clamp(plateH * 0.24, 6, 16)
    local pts = {
      {
        plateX + cut,
        plateY
      },
      {
        plateX + plateW - cut,
        plateY
      },
      {
        plateX + plateW,
        plateY + cut
      },
      {
        plateX + plateW,
        plateY + plateH - cut
      },
      {
        plateX + plateW - cut,
        plateY + plateH
      },
      {
        plateX + cut,
        plateY + plateH
      },
      {
        plateX,
        plateY + plateH - cut
      },
      {
        plateX,
        plateY + cut
      }
    }
    SetRect(data.PlateBGCore, plateX + cut, plateY, math.max(1, plateW - cut * 2), plateH)
    SetRect(data.PlateBGMid, plateX, plateY + cut, plateW, math.max(1, plateH - cut * 2))
    local bandInset = math.max(2.0, cut * 0.6)
    local bandW = math.max(1, plateW - bandInset * 2)
    local bandH = math.max(1, plateH * 0.18)
    SetRect(data.PlateTopGlow, plateX + bandInset, plateY + plateH * 0.12, bandW, bandH)
    SetRect(data.PlateBottomShade, plateX + bandInset, plateY + plateH * 0.7, bandW, bandH)
    local fillT = math.max(1.0, cut * 1.22)
    SetLine(data.PlateCornerFill[1], plateX, plateY + cut, plateX + cut, plateY, fillT)
    SetLine(data.PlateCornerFill[2], plateX + plateW - cut, plateY, plateX + plateW, plateY + cut, fillT)
    SetLine(data.PlateCornerFill[3], plateX + plateW, plateY + plateH - cut, plateX + plateW - cut, plateY + plateH, fillT)
    SetLine(data.PlateCornerFill[4], plateX + cut, plateY + plateH, plateX, plateY + plateH - cut, fillT)
    local textPad = math.max(6.0, cut * 0.6)
    SetRect(data.TitleText, plateX + textPad, plateY + 2, plateW - textPad * 2, plateH - 4)
    SetFontSize(data.TitleText.Widget, nameFont)
    for i = 1, 8 do
      local a = pts[i]
      local b = pts[i % 8 + 1]
      SetLine(data.PlateLines[i], a[1], a[2], b[1], b[2], Clamp(3.1 * s, 1.2, 2.8))
    end
    local statusX = plateCX - statusW * 0.5
    for i = 1, 4 do
      local bx = statusX + (i - 1) * (q + gap)
      SetRect(data.StatusOuter[i], bx, statusY, q, q)
      local inset = math.max(2, q * 0.14)
      SetRect(data.StatusInner[i], bx + inset, statusY + inset, q - inset * 2, q - inset * 2)
    end
    data.LastScale = s
    data._VisName = nil
    data._VisBracket = nil
    data._VisHealth = nil
  end
  local UpdateHealthSegments = function(data, pct, isAI)
    if not data then
      return
    end
    local themeColor = CV2Color("EspV2ColorHealth", isAI and 3 or 1)
    local progress = math.max(0, math.min(1, pct or 0)) * 4.0
    for i = 1, 4 do
      local c
      if i <= progress then
        c = themeColor
      elseif progress > i - 1 then
        c = COLORS.White
      else
        c = COLORS.Gray
      end
      SetBorderColor(data.StatusInner[i], c)
    end
  end
  
  function ClearVisionV2.RemoveEnemy(key)
    local data = ClearVisionV2.EnemyWidgets[key]
    if data then
      if data.Root then
        DestroyWidget(data.Root)
      end
      if data.SnapLine and data.SnapLine.Widget then
        DestroyWidget(data.SnapLine.Widget)
      end
      if data.DistanceText and data.DistanceText.Widget then
        DestroyWidget(data.DistanceText.Widget)
      end
      if data.DistanceTextBack and data.DistanceTextBack.Widget then
        DestroyWidget(data.DistanceTextBack.Widget)
      end
    end
    ClearVisionV2.EnemyWidgets[key] = nil
    ClearVisionV2.EnemyCache[key] = nil
    ClearVisionV2.EnemyMeta[key] = nil
    ClearVisionV2._ProjectionCache[key] = nil
  end
  
  local CreateCounterOverlay = function()
    if ClearVisionV2.Counter and IsValid(ClearVisionV2.Counter.Root) then
      return ClearVisionV2.Counter
    end
    if not ClearVisionV2.InitCanvas(false) then
      return nil
    end
    local parent = ClearVisionV2.ESPCanvas
    if not IsValid(parent) then
      return nil
    end
    local root = NewWidget("/Script/UMG.CanvasPanel", parent)
    if not root then
      return nil
    end
    local slot = AddChild(parent, root, 60)
    if not slot then
      DestroyWidget(root)
      return nil
    end
    local c = {
      Root = root,
      Slot = slot,
      LeftOuter = {},
      RightOuter = {},
      LeftInner = {},
      RightInner = {},
      LeftCornerFill = {},
      RightCornerFill = {},
      Diamond = {},
      DiamondInner = {},
      Crown = {},
      Helmet = {}
    }
    c.LeftCore = CreateBorder(root, COLORS.BloodRedDim, 0)
    c.LeftMid = CreateBorder(root, COLORS.BloodRed, 0)
    c.RightCore = CreateBorder(root, COLORS.YellowDim, 0)
    c.RightMid = CreateBorder(root, COLORS.Yellow, 0)
    c.LeftTopGlow = CreateBorder(root, COLORS.BloodRedSoft, 1)
    c.LeftBottomShade = CreateBorder(root, COLORS.BloodRedShade, 1)
    c.RightTopGlow = CreateBorder(root, COLORS.YellowSoft, 1)
    c.RightBottomShade = CreateBorder(root, COLORS.YellowShade, 1)
    c.CenterRedCore = CreateBorder(root, COLORS.RedDim, 1)
    c.CenterRedGlow = CreateBorder(root, COLORS.RedSoft, 2)
    c.CenterGreenCore = CreateBorder(root, COLORS.GreenDim, 3)
    c.CenterGreenGlow = CreateBorder(root, COLORS.GreenSoft, 4)
    c.PlayerText = CreateText(root, "PLAYER: 0", COLORS.White, 20, 8)
    c.BotText = CreateText(root, "BOT: 0", COLORS.BotRedText, 20, 8)
    for i = 1, 8 do
      c.LeftOuter[i] = CreateBorder(root, COLORS.BloodRedBright, 4)
    end
    for i = 1, 8 do
      c.RightOuter[i] = CreateBorder(root, COLORS.YellowBright, 4)
    end
    for i = 1, 8 do
      c.LeftInner[i] = CreateBorder(root, COLORS.BloodRed, 3)
    end
    for i = 1, 8 do
      c.RightInner[i] = CreateBorder(root, COLORS.Yellow, 3)
    end
    for i = 1, 4 do
      c.LeftCornerFill[i] = CreateBorder(root, COLORS.BloodRedDim, 1)
    end
    for i = 1, 4 do
      c.RightCornerFill[i] = CreateBorder(root, COLORS.YellowDim, 1)
    end
    for i = 1, 4 do
      c.Diamond[i] = CreateBorder(root, COLORS.RedBright, 6)
    end
    for i = 1, 4 do
      c.DiamondInner[i] = CreateBorder(root, COLORS.GreenBright, 7)
    end
    for i = 1, 7 do
      c.Crown[i] = CreateBorder(root, COLORS.BloodRedBright, 7)
    end
    for i = 1, 9 do
      c.Helmet[i] = CreateBorder(root, COLORS.YellowBright, 7)
    end
    c.LeftDivider = CreateBorder(root, COLORS.BloodRedBright, 5)
    c.RightDivider = CreateBorder(root, COLORS.YellowBright, 5)
    c.StarH = CreateBorder(root, COLORS.GoldBright, 7)
    c.StarV = CreateBorder(root, COLORS.GoldBright, 7)
    if not (c.LeftCore and c.LeftMid and c.RightCore and c.RightMid and c.CenterRedCore and c.CenterGreenCore and c.PlayerText and c.BotText and c.StarH) or not c.StarV then
      DestroyWidget(root)
      return nil
    end
    ClearVisionV2.Counter = c
    return c
  end
  local UpdateCounterOverlay = function(pc)
    local c = CreateCounterOverlay()
    if not c then
      return
    end
    local viewW, viewH = GetViewportSize(pc)
    local screenW = Clamp(viewW * 0.248, 208, 420)
    local screenH = Clamp(screenW * 0.105, 24, 42)
    local top = Clamp(viewH * 0.026, 10, 30)
    local topLeft = ScreenToCanvas({
      X = (viewW - screenW) * 0.5,
      Y = top
    })
    local bottomRight = ScreenToCanvas({
      X = (viewW + screenW) * 0.5,
      Y = top + screenH
    })
    local w = bottomRight.X - topLeft.X
    local h = bottomRight.Y - topLeft.Y
    if w <= 0 or h <= 0 then
      return
    end
    pcall(function()
      c.Slot:SetPosition(V2(topLeft.X, topLeft.Y))
      c.Slot:SetSize(V2(w, h))
    end)
    local half = w * 0.5
    local centerGap = Clamp(h * 0.76, 14, 30)
    local leftX0, leftX1 = 0, half - centerGap * 0.5
    local rightX0, rightX1 = half + centerGap * 0.5, w
    local bevel = Clamp(h * 0.22, 5, 10)
    local thick = Clamp(h * 0.045, 1.0, 2.2)
    local octagon = function(x0, x1, y0, y1, b)
      return {
        {
          x0 + b,
          y0
        },
        {
          x1 - b,
          y0
        },
        {
          x1,
          y0 + b
        },
        {
          x1,
          y1 - b
        },
        {
          x1 - b,
          y1
        },
        {
          x0 + b,
          y1
        },
        {
          x0,
          y1 - b
        },
        {
          x0,
          y0 + b
        }
      }
    end
    local drawLoop = function(lines, pts, t)
      for i = 1, 8 do
        local a, b = pts[i], pts[i % 8 + 1]
        SetLine(lines[i], a[1], a[2], b[1], b[2], t)
      end
    end
    local leftPts = octagon(leftX0, leftX1, 0, h, bevel)
    local rightPts = octagon(rightX0, rightX1, 0, h, bevel)
    drawLoop(c.LeftOuter, leftPts, thick)
    drawLoop(c.RightOuter, rightPts, thick)
    local inset = Clamp(h * 0.105, 2.2, 4.6)
    local leftInner = octagon(leftX0 + inset, leftX1 - inset, inset, h - inset, math.max(2, bevel - inset * 0.35))
    local rightInner = octagon(rightX0 + inset, rightX1 - inset, inset, h - inset, math.max(2, bevel - inset * 0.35))
    drawLoop(c.LeftInner, leftInner, math.max(0.8, thick * 0.62))
    drawLoop(c.RightInner, rightInner, math.max(0.8, thick * 0.62))
    SetRect(c.LeftCore, leftX0 + bevel, 0, math.max(1, leftX1 - leftX0 - bevel * 2), h)
    SetRect(c.LeftMid, leftX0, bevel, math.max(1, leftX1 - leftX0), math.max(1, h - bevel * 2))
    SetRect(c.RightCore, rightX0 + bevel, 0, math.max(1, rightX1 - rightX0 - bevel * 2), h)
    SetRect(c.RightMid, rightX0, bevel, math.max(1, rightX1 - rightX0), math.max(1, h - bevel * 2))
    local fillT = math.max(1.0, bevel * 1.28)
    SetLine(c.LeftCornerFill[1], leftX0, bevel, leftX0 + bevel, 0, fillT)
    SetLine(c.LeftCornerFill[2], leftX1 - bevel, 0, leftX1, bevel, fillT)
    SetLine(c.LeftCornerFill[3], leftX1, h - bevel, leftX1 - bevel, h, fillT)
    SetLine(c.LeftCornerFill[4], leftX0 + bevel, h, leftX0, h - bevel, fillT)
    SetLine(c.RightCornerFill[1], rightX0, bevel, rightX0 + bevel, 0, fillT)
    SetLine(c.RightCornerFill[2], rightX1 - bevel, 0, rightX1, bevel, fillT)
    SetLine(c.RightCornerFill[3], rightX1, h - bevel, rightX1 - bevel, h, fillT)
    SetLine(c.RightCornerFill[4], rightX0 + bevel, h, rightX0, h - bevel, fillT)
    local glowXPad = bevel + inset
    local bandH = math.max(1, h * 0.18)
    SetRect(c.LeftTopGlow, leftX0 + glowXPad, h * 0.1, math.max(1, leftX1 - leftX0 - glowXPad * 2), bandH)
    SetRect(c.LeftBottomShade, leftX0 + glowXPad, h * 0.71, math.max(1, leftX1 - leftX0 - glowXPad * 2), bandH)
    SetRect(c.RightTopGlow, rightX0 + glowXPad, h * 0.1, math.max(1, rightX1 - rightX0 - glowXPad * 2), bandH)
    SetRect(c.RightBottomShade, rightX0 + glowXPad, h * 0.71, math.max(1, rightX1 - rightX0 - glowXPad * 2), bandH)
    local cx, cy = half, h * 0.5
    local diamondR = h * 0.6
    local innerR = diamondR * 0.58
    local d = {
      {
        cx,
        cy - diamondR
      },
      {
        cx + diamondR,
        cy
      },
      {
        cx,
        cy + diamondR
      },
      {
        cx - diamondR,
        cy
      }
    }
    local di = {
      {
        cx,
        cy - innerR
      },
      {
        cx + innerR,
        cy
      },
      {
        cx,
        cy + innerR
      },
      {
        cx - innerR,
        cy
      }
    }
    for i = 1, 4 do
      SetLine(c.Diamond[i], d[i][1], d[i][2], d[i % 4 + 1][1], d[i % 4 + 1][2], math.max(thick, 1.1))
    end
    for i = 1, 4 do
      SetLine(c.DiamondInner[i], di[i][1], di[i][2], di[i % 4 + 1][1], di[i % 4 + 1][2], math.max(thick * 0.78, 1.0))
    end
    SetRect(c.CenterRedCore, cx - diamondR * 0.38, cy - diamondR * 0.68, diamondR * 0.76, diamondR * 1.36)
    SetRect(c.CenterRedGlow, cx - diamondR * 0.26, cy - diamondR * 0.5, diamondR * 0.52, diamondR * 0.38)
    SetRect(c.CenterGreenCore, cx - innerR * 0.34, cy - innerR * 0.62, innerR * 0.68, innerR * 1.24)
    SetRect(c.CenterGreenGlow, cx - innerR * 0.2, cy - innerR * 0.4, innerR * 0.4, innerR * 0.28)
    SetBorderColor(c.CenterRedCore, COLORS.RedDim)
    SetBorderColor(c.CenterRedGlow, COLORS.RedSoft)
    SetBorderColor(c.CenterGreenCore, COLORS.GreenDim)
    SetBorderColor(c.CenterGreenGlow, COLORS.GreenSoft)
    SetLine(c.StarH, cx - h * 0.1, cy, cx + h * 0.1, cy, math.max(1.0, thick * 0.8))
    SetLine(c.StarV, cx, cy - h * 0.14, cx, cy + h * 0.14, math.max(1.0, thick * 0.8))
    if c.StarH then
      SetVisible(c.StarH.Widget, false)
    end
    if c.StarV then
      SetVisible(c.StarV.Widget, false)
    end
    local lcx = leftX0 + (leftX1 - leftX0) * 0.14
    local ly = cy
    local rw = h * 0.23
    local rh = h * 0.24
    local crownPts = {
      {
        lcx - rw,
        ly + rh * 0.55
      },
      {
        lcx - rw * 0.72,
        ly - rh * 0.55
      },
      {
        lcx - rw * 0.18,
        ly + rh * 0.02
      },
      {
        lcx,
        ly - rh * 0.78
      },
      {
        lcx + rw * 0.2,
        ly + rh * 0.02
      },
      {
        lcx + rw * 0.72,
        ly - rh * 0.55
      },
      {
        lcx + rw,
        ly + rh * 0.55
      }
    }
    for i = 1, 6 do
      SetLine(c.Crown[i], crownPts[i][1], crownPts[i][2], crownPts[i + 1][1], crownPts[i + 1][2], math.max(1, thick * 1.05))
    end
    SetLine(c.Crown[7], lcx - rw, ly + rh * 0.7, lcx + rw, ly + rh * 0.7, math.max(1, thick * 1.05))
    local rcx = rightX1 - (rightX1 - rightX0) * 0.14
    local topY = ly - rh * 0.75
    local botY = ly + rh * 0.75
    local hw = rw * 0.92
    local hp = {
      {
        rcx - hw,
        ly - rh * 0.4
      },
      {
        rcx - hw * 0.62,
        topY
      },
      {
        rcx,
        topY - rh * 0.1
      },
      {
        rcx + hw * 0.62,
        topY
      },
      {
        rcx + hw,
        ly - rh * 0.4
      },
      {
        rcx + hw * 0.76,
        botY
      },
      {
        rcx + hw * 0.18,
        ly + rh * 0.28
      },
      {rcx, botY},
      {
        rcx - hw * 0.18,
        ly + rh * 0.28
      },
      {
        rcx - hw * 0.76,
        botY
      }
    }
    for i = 1, 9 do
      SetLine(c.Helmet[i], hp[i][1], hp[i][2], hp[i + 1][1], hp[i + 1][2], math.max(1, thick * 1.0))
    end
    local leftDivX = leftX0 + (leftX1 - leftX0) * 0.25
    local rightDivX = rightX1 - (rightX1 - rightX0) * 0.25
    SetLine(c.LeftDivider, leftDivX, h * 0.2, leftDivX, h * 0.8, math.max(1, thick * 0.85))
    SetLine(c.RightDivider, rightDivX, h * 0.2, rightDivX, h * 0.8, math.max(1, thick * 0.85))
    local font = Clamp(h * 0.42, 10, 19)
    SetRect(c.PlayerText, leftDivX + h * 0.12, h * 0.12, leftX1 - leftDivX - h * 0.2, h * 0.76)
    SetRect(c.BotText, rightX0 + h * 0.12, h * 0.12, rightDivX - rightX0 - h * 0.2, h * 0.76)
    SetFontSize(c.PlayerText.Widget, font)
    SetFontSize(c.BotText.Widget, font)
    SetFontBold(c.PlayerText.Widget)
    SetFontBold(c.BotText.Widget)
    local playerCountColor = CV2Color("EspV2ColorCount1", 1)
    local botCountColor = CV2Color("EspV2ColorCount2", 3)
    SetTextColor(c.PlayerText.Widget, playerCountColor)
    SetTextColor(c.BotText.Widget, botCountColor)
    for _, item in ipairs(c.LeftOuter or {}) do
      SetBorderColor(item, playerCountColor)
    end
    for _, item in ipairs(c.LeftInner or {}) do
      SetBorderColor(item, playerCountColor)
    end
    for _, item in ipairs(c.RightOuter or {}) do
      SetBorderColor(item, botCountColor)
    end
    for _, item in ipairs(c.RightInner or {}) do
      SetBorderColor(item, botCountColor)
    end
    SetTextValue(c.PlayerText, "PLAYER: " .. tostring(ClearVisionV2.RealEnemyCount or 0))
    SetTextValue(c.BotText, "BOT: " .. tostring(ClearVisionV2.BotEnemyCount or 0))
  end
  local AppendPawnCollection = function(out, seen, collection)
    if collection == nil then
      return
    end
    local addedByArray = false
    pcall(function()
      if type(collection.Num) == "function" and type(collection.Get) == "function" then
        local n = tonumber(collection:Num()) or 0
        for i = 0, n - 1 do
          local pawn = collection:Get(i)
          if IsValid(pawn) and not seen[pawn] then
            seen[pawn] = true
            out[#out + 1] = pawn
          end
        end
        addedByArray = true
      end
    end)
    if addedByArray then
      return
    end
    pcall(function()
      for _, pawn in pairs(collection) do
        if IsValid(pawn) and not seen[pawn] then
          seen[pawn] = true
          out[#out + 1] = pawn
        end
      end
    end)
  end
  local CollectPlayerPawns = function()
    local out, seen = {}, {}
    pcall(function()
      if Game and Game.GetAllPlayerPawns then
        AppendPawnCollection(out, seen, Game:GetAllPlayerPawns())
      end
    end)
    pcall(function()
      if GameplayData and GameplayData.GetAllPlayerCharacters then
        AppendPawnCollection(out, seen, GameplayData.GetAllPlayerCharacters())
      end
    end)
    pcall(function()
      if GameplayData and GameplayData.GameCharacters then
        AppendPawnCollection(out, seen, GameplayData.GameCharacters)
      end
    end)
    return out
  end
  
  function ClearVisionV2.RefreshEnemies()
    if not ClearVisionV2.Active then
      return false
    end
    local pc = GetController()
    local me = GetLocalPawn(pc)
    if not IsValid(pc) or not IsValid(me) then
      return false
    end
    local myTeam = GetTeamID(me)
    local myLoc = GetActorLocation(me)
    if not myLoc then
      return false
    end
    local pawns = CollectPlayerPawns()
    if type(pawns) ~= "table" then
      return false
    end
    local candidates = {}
    local seen = {}
    pcall(function()
      for _, pawn in pairs(pawns) do
        if IsValid(pawn) and pawn ~= me and IsAlive(pawn) then
          local team = GetTeamID(pawn)
          local sameTeam = false
          if myTeam ~= nil and team ~= nil then
            local myNum, teamNum = tonumber(myTeam), tonumber(team)
            if myNum and teamNum then
              sameTeam = 0 < myNum and 0 < teamNum and myNum == teamNum
            else
              sameTeam = tostring(myTeam) ~= "" and tostring(team) ~= "" and tostring(team) == tostring(myTeam)
            end
          end
          if not sameTeam then
            local loc = GetActorLocation(pawn)
            local d = DistanceMeters(myLoc, loc)
            if d <= ClearVisionV2.RangeMeters then
              local key = tostring(GetPlayerKey(pawn) or pawn)
              if not seen[key] then
                seen[key] = true
                local name, resolved = GetPlayerName(pawn)
                local bot = IsAI(pawn)
                candidates[#candidates + 1] = {
                  Key = key,
                  Pawn = pawn,
                  Distance = d,
                  Name = name,
                  NameResolved = resolved,
                  IsAI = bot
                }
              end
            end
          end
        end
      end
    end)
    table.sort(candidates, function(a, b)
      return a.Distance < b.Distance
    end)
    local selected, meta = {}, {}
    local realCount, botCount = 0, 0
    local count = math.min(#candidates, ClearVisionV2.MaxEnemies)
    for i = 1, count do
      local c = candidates[i]
      selected[c.Key] = c.Pawn
      meta[c.Key] = {
        Name = c.Name,
        NameResolved = c.NameResolved,
        IsAI = c.IsAI
      }
      if c.IsAI then
        botCount = botCount + 1
      else
        realCount = realCount + 1
      end
    end
    local stale = {}
    for key in pairs(ClearVisionV2.EnemyCache) do
      if selected[key] == nil or selected[key] ~= ClearVisionV2.EnemyCache[key] then
        stale[#stale + 1] = key
      end
    end
    for _, key in ipairs(stale) do
      ClearVisionV2.RemoveEnemy(key)
    end
    local countChanged = ClearVisionV2.RealEnemyCount ~= realCount or ClearVisionV2.BotEnemyCount ~= botCount
    ClearVisionV2.EnemyCache = selected
    ClearVisionV2.EnemyMeta = meta
    ClearVisionV2.RealEnemyCount = realCount
    ClearVisionV2.BotEnemyCount = botCount
    if CV2Flag("EspV2Counter", true) and (countChanged or not ClearVisionV2.Counter) then
      UpdateCounterOverlay(pc)
    end
    return true
  end
  
  local GetCameraContext = function(pc)
    if not IsValid(pc) then
      return nil, nil
    end
    local camLoc, camYaw, mgr
    pcall(function()
      if pc.GetPlayerCameraManager then
        mgr = pc:GetPlayerCameraManager()
      end
      if not IsValid(mgr) then
        mgr = pc.PlayerCameraManager
      end
    end)
    if IsValid(mgr) then
      pcall(function()
        if mgr.GetCameraLocation then
          camLoc = mgr:GetCameraLocation()
        end
      end)
      pcall(function()
        if mgr.GetCameraRotation then
          local r = mgr:GetCameraRotation()
          if r and r.Yaw ~= nil then
            camYaw = math.rad(r.Yaw)
          end
        end
      end)
    end
    if camYaw == nil then
      pcall(function()
        if pc.GetControlRotation then
          local r = pc:GetControlRotation()
          if r and r.Yaw ~= nil then
            camYaw = math.rad(r.Yaw)
          end
        end
      end)
    end
    if not camLoc then
      local pawn = GetLocalPawn(pc)
      camLoc = GetActorLocation(pawn)
    end
    return camLoc, camYaw
  end
  local CanvasBounds = function(viewW, viewH)
    local a = ScreenToCanvas({X = 0, Y = 0})
    local b = ScreenToCanvas({X = viewW, Y = viewH})
    return math.min(a.X, b.X), math.max(a.X, b.X), math.min(a.Y, b.Y), math.max(a.Y, b.Y)
  end
  local IsCanvasOnScreen = function(p, viewW, viewH, margin, bounds)
    if not p then
      return false
    end
    margin = margin or 2
    local minX, maxX, minY, maxY
    if bounds then
      minX, maxX, minY, maxY = bounds[1], bounds[2], bounds[3], bounds[4]
    else
      minX, maxX, minY, maxY = CanvasBounds(viewW, viewH)
    end
    return p.X >= minX + margin and p.X <= maxX - margin and p.Y >= minY + margin and p.Y <= maxY - margin
  end
  local Get360Angle = function(pc, worldLoc, centerCanvas, camLoc, camYaw)
    if not worldLoc or not centerCanvas then
      return nil
    end
    local pix = V2(0, 0)
    local projected = false
    pcall(function()
      local res = pc:ProjectWorldLocationToScreen(worldLoc, pix, true)
      projected = res == true or res == 1
    end)
    if projected then
      local cp = ScreenToCanvas(pix)
      local dx, dy = cp.X - centerCanvas.X, cp.Y - centerCanvas.Y
      if math.abs(dx) > 0.05 or math.abs(dy) > 0.05 then
        return math.atan2 and math.atan2(dy, dx) or math.atan(dy, dx)
      end
    end
    if not camLoc or camYaw == nil then
      camLoc, camYaw = GetCameraContext(pc)
    end
    if not camLoc or camYaw == nil then
      return nil
    end
    local dx = (worldLoc.X or 0) - (camLoc.X or 0)
    local dy = (worldLoc.Y or 0) - (camLoc.Y or 0)
    local cy, sy = math.cos(camYaw), math.sin(camYaw)
    local forward = dx * cy + dy * sy
    local right = -dx * sy + dy * cy
    if math.abs(forward) < 0.001 and math.abs(right) < 0.001 then
      return nil
    end
    return math.atan2 and math.atan2(-forward, right) or math.atan(-forward, right)
  end
  local GetEdgePosition = function(angle, centerCanvas, viewW, viewH, margin, bounds)
    if angle == nil then
      return nil
    end
    local minX, maxX, minY, maxY
    if bounds then
      minX, maxX, minY, maxY = bounds[1], bounds[2], bounds[3], bounds[4]
    else
      minX, maxX, minY, maxY = CanvasBounds(viewW, viewH)
    end
    margin = margin or 42
    local halfW = math.max(8, math.min(centerCanvas.X - minX, maxX - centerCanvas.X) - margin)
    local halfH = math.max(8, math.min(centerCanvas.Y - minY, maxY - centerCanvas.Y) - margin)
    local dx, dy = math.cos(angle), math.sin(angle)
    local ax, ay = math.abs(dx), math.abs(dy)
    local tx = 1.0E-4 < ax and halfW / ax or 1.0E9
    local ty = 1.0E-4 < ay and halfH / ay or 1.0E9
    local t = math.min(tx, ty)
    return {
      X = centerCanvas.X + dx * t,
      Y = centerCanvas.Y + dy * t
    }
  end
  local PlaceDistanceText = function(data, text, font, x, y, color)
    if not (data and data.DistanceText) or not data.DistanceTextBack then
      return
    end
    text = tostring(text or "--m")
    font = Clamp(font or 18, 13, 42)
    local width = Clamp(#text * font * 0.72 + 12, 46, 180)
    local height = Clamp(font * 1.35, 24, 58)
    local drawX = x - width * 0.5
    local drawY = y - height * 0.5
    SetRect(data.DistanceTextBack, drawX + 1.0, drawY + 1.0, width, height)
    SetRect(data.DistanceText, drawX, drawY, width, height)
    if not data.LastDistanceAppliedFont or math.abs(data.LastDistanceAppliedFont - font) > 0.49 then
      SetFontSize(data.DistanceTextBack.Widget, font)
      SetFontSize(data.DistanceText.Widget, font)
      data.LastDistanceAppliedFont = font
    end
    if data.LastDistanceRenderedText ~= text then
      SetTextValue(data.DistanceTextBack, text)
      SetTextValue(data.DistanceText, text)
      data.LastDistanceRenderedText = text
    end
    SetDistanceVisible(data, true)
  end
  
  function ClearVisionV2.Update()
    if not CV2Flag("EspV2Enabled", false) then
      if ClearVisionV2.Active then
        ClearVisionV2.Stop()
      end
      return false
    end
    if not ClearVisionV2.Active then
      return false
    end
    if not ClearVisionV2.InitCanvas(false) then
      return false
    end
    local pc = GetController()
    local me = GetLocalPawn(pc)
    if not IsValid(pc) or not IsValid(me) then
      return false
    end
    ClearVisionV2._FrameSerial = (ClearVisionV2._FrameSerial or 0) + 1
    local frameSerial = ClearVisionV2._FrameSerial
    if frameSerial == 1 or frameSerial % (ClearVisionV2._TransformEveryNFrames or 6) == 0 then
      ClearVisionV2.UpdateCanvasTransform(pc)
    end
    if CV2Flag("EspV2Counter", true) then
      if not (ClearVisionV2.Counter and IsValid(ClearVisionV2.Counter.Root)) or frameSerial % (ClearVisionV2._CounterEveryNFrames or 6) == 0 then
        UpdateCounterOverlay(pc)
      end
      if ClearVisionV2.Counter and ClearVisionV2.Counter.Root and ClearVisionV2._CounterVisible ~= true then
        SetVisible(ClearVisionV2.Counter.Root, true)
        ClearVisionV2._CounterVisible = true
      end
    elseif ClearVisionV2.Counter and ClearVisionV2.Counter.Root and ClearVisionV2._CounterVisible ~= false then
      SetVisible(ClearVisionV2.Counter.Root, false)
      ClearVisionV2._CounterVisible = false
    end
    local myLoc = GetActorLocation(me)
    if not myLoc then
      return false
    end
    local viewW, viewH = GetViewportSize(pc)
    local topOrigin = ScreenToCanvas({
      X = viewW * 0.5,
      Y = 0
    })
    local centerCanvas = ScreenToCanvas({
      X = viewW * 0.5,
      Y = viewH * 0.5
    })
    local frameBounds = {
      CanvasBounds(viewW, viewH)
    }
    local camLoc, camYaw = GetCameraContext(pc)
    local camCos, camSin
    if camYaw ~= nil then
      camCos, camSin = math.cos(camYaw), math.sin(camYaw)
    end
    for key, character in pairs(ClearVisionV2.EnemyCache) do
      if not IsValid(character) or not IsAlive(character) then
        ClearVisionV2.RemoveEnemy(key)
      else
        local headLoc, feetLoc = GetCharacterBounds(character)
        local worldLoc
        if headLoc and feetLoc then
          worldLoc = {
            X = ((headLoc.X or 0) + (feetLoc.X or 0)) * 0.5,
            Y = ((headLoc.Y or 0) + (feetLoc.Y or 0)) * 0.5,
            Z = ((headLoc.Z or 0) + (feetLoc.Z or 0)) * 0.5
          }
        end
        local data = ClearVisionV2.EnemyWidgets[key]
        data = data or CreateEnemyWidget(key)
        if data and headLoc and feetLoc and worldLoc then
          local meta = ClearVisionV2.EnemyMeta[key] or {}
          local isAI = meta.IsAI == true
          local colorSignature = tostring(_G.FufuModConfig.EspV2ColorBox) .. ":" .. tostring(_G.FufuModConfig.EspV2ColorName) .. ":" .. tostring(_G.FufuModConfig.EspV2ColorHealth) .. ":" .. tostring(_G.FufuModConfig.EspV2ColorLine)
          if data.LastThemeAI ~= isAI or data._WeowColorSignature ~= colorSignature then
            ApplyEnemyTheme(data, isAI)
          end
          local themeColor = CV2Color("EspV2ColorHealth", isAI and 3 or 1)
          local proj = ClearVisionV2._ProjectionCache[key]
          if not proj then
            proj = {
              Head = {},
              Feet = {}
            }
            ClearVisionV2._ProjectionCache[key] = proj
          end
          local headOK, head = ProjectToCanvas(pc, headLoc, proj.Head)
          local feetOK, feet = ProjectToCanvas(pc, feetLoc, proj.Feet)
          local headInside = headOK and IsCanvasOnScreen(head, viewW, viewH, 0, frameBounds)
          local feetInside = feetOK and IsCanvasOnScreen(feet, viewW, viewH, 0, frameBounds)
          local bodyH = headOK and feetOK and head and feet and feet.Y - head.Y or nil
          local inFront = true
          if camLoc and camYaw ~= nil and worldLoc then
            local dx = (worldLoc.X or 0) - (camLoc.X or 0)
            local dy = (worldLoc.Y or 0) - (camLoc.Y or 0)
            inFront = 0 < dx * (camCos or math.cos(camYaw)) + dy * (camSin or math.sin(camYaw))
          end
          local onScreen = inFront and headInside and feetInside and bodyH and 12 < bodyH and bodyH < 3000
          local distance = DistanceMeters(myLoc, worldLoc)
          local rounded = math.max(0, math.floor(distance + 0.5))
          if data and data.LastDistanceRounded ~= rounded then
            data.LastDistanceRounded = rounded
            data.LastDistanceText = tostring(rounded) .. "m"
          end
          local distText = data and data.LastDistanceText or tostring(rounded) .. "m"
          if onScreen then
            local s = bodyH / REF_BODY_SPAN
            local centerX = (head.X + feet.X) * 0.5
            local rootX = centerX - REF_W * s * 0.5
            local rootY = feet.Y - REF_BODY_BOTTOM * s
            local name = meta.Name
            if not name or name == "" then
              name = select(1, GetPlayerName(character))
            end
            name = tostring(name or "ENEMY")
            if not data.LastScale or math.abs(data.LastScale - s) > 0.003 or data.LastName ~= name then
              LayoutEnemy(data, s, name)
              data.LastName = name
              ApplyEnemyTheme(data, isAI)
            end
            if not (data.LastX and not (math.abs(data.LastX - rootX) > 0.2) and data.LastY) or 0.2 < math.abs(data.LastY - rootY) then
              pcall(function()
                data.RootSlot:SetPosition(V2(rootX, rootY))
              end)
              data.LastX, data.LastY = rootX, rootY
            end
            if data.LastRenderedName ~= name then
              SetTextValue(data.TitleText, name)
              data.LastRenderedName = name
            end
            ApplyV2FeatureVisibility(data)
            local health = GetHealthPercent(character)
            if data.LastHealth == nil or math.abs(data.LastHealth - health) > 0.01 or data.LastHealthAI ~= isAI then
              UpdateHealthSegments(data, health, isAI)
              data.LastHealth = health
              data.LastHealthAI = isAI
            end
            if data.SnapLine and topOrigin and CV2Flag("EspV2SnapLine", true) then
              SetLine(data.SnapLine, topOrigin.X, topOrigin.Y, head.X, head.Y, 1.5)
              SetSnapVisible(data, true)
            elseif data.SnapLine then
              SetSnapVisible(data, false)
            end
            local distFont = Clamp(60 * s, 13, 42)
            local distGap = Clamp(16 * s, 8, 16)
            local distanceTextColor = isAI and COLORS.BotRedText or COLORS.White
            if CV2Flag("EspV2Distance", true) then
              PlaceDistanceText(data, distText, distFont, feet.X, feet.Y + distGap + distFont * 0.58, distanceTextColor)
            else
              SetDistanceVisible(data, false)
            end
            data.LastDistanceFont = distFont
            SetRootVisible(data, true)
          else
            SetRootVisible(data, false)
            if data.SnapLine then
              SetSnapVisible(data, false)
            end
            local angle = Get360Angle(pc, worldLoc, centerCanvas, camLoc, camYaw)
            local edge = GetEdgePosition(angle, centerCanvas, viewW, viewH, 48, frameBounds)
            if edge and CV2Flag("EspV2Distance", true) and CV2Flag("EspV2Offscreen", true) then
              local font = data.LastDistanceFont or 18
              local distanceTextColor = isAI and COLORS.BotRedText or COLORS.White
              PlaceDistanceText(data, distText, font, edge.X, edge.Y, distanceTextColor)
            else
              SetDistanceVisible(data, false)
            end
          end
        elseif data then
          SetRootVisible(data, false)
          if data.SnapLine then
            SetSnapVisible(data, false)
          end
          SetDistanceVisible(data, false)
        end
      end
    end
    return true
  end
  
  function ClearVisionV2.RemoveTimers()
    ClearVisionV2._TimerGeneration = (ClearVisionV2._TimerGeneration or 0) + 1
    local owner = ClearVisionV2.TimerOwner
    if IsValid(owner) then
      if ClearVisionV2.ScanTimer then
        pcall(function()
          owner:RemoveGameTimer(ClearVisionV2.ScanTimer)
        end)
      end
      if ClearVisionV2.DrawTimer then
        pcall(function()
          owner:RemoveGameTimer(ClearVisionV2.DrawTimer)
        end)
      end
    end
    ClearVisionV2.ScanTimer = nil
    ClearVisionV2.DrawTimer = nil
    ClearVisionV2.TimerOwner = nil
  end
  
  function ClearVisionV2.Stop()
    ClearVisionV2.Active = false
    ClearVisionV2.RemoveTimers()
    for key, data in pairs(ClearVisionV2.EnemyWidgets) do
      if data then
        if data.Root then
          DestroyWidget(data.Root)
        end
        if data.SnapLine and data.SnapLine.Widget then
          DestroyWidget(data.SnapLine.Widget)
        end
        if data.DistanceText and data.DistanceText.Widget then
          DestroyWidget(data.DistanceText.Widget)
        end
        if data.DistanceTextBack and data.DistanceTextBack.Widget then
          DestroyWidget(data.DistanceTextBack.Widget)
        end
      end
      ClearVisionV2.EnemyWidgets[key] = nil
    end
    if ClearVisionV2.Counter and ClearVisionV2.Counter.Root then
      DestroyWidget(ClearVisionV2.Counter.Root)
    end
    ClearVisionV2.Counter = nil
    ClearVisionV2.EnemyCache = {}
    ClearVisionV2.EnemyMeta = {}
    ClearVisionV2._ProjectionCache = {}
    ClearVisionV2.RealEnemyCount = 0
    ClearVisionV2.BotEnemyCount = 0
    ClearVisionV2._FrameSerial = 0
    ClearVisionV2._CounterVisible = nil
    ClearVisionV2.Controller = nil
    ClearVisionV2.LocalPawn = nil
    ClearVisionV2.ESPCanvas = nil
    ClearVisionV2._SessionWorld = nil
    ClearVisionV2._SessionController = nil
    ClearVisionV2._SessionPawn = nil
    ClearVisionV2._SessionCanvas = nil
    local retryOwner = ClearVisionV2.StartRetryOwner
    local retryTimer = ClearVisionV2.StartRetryTimer
    ClearVisionV2.StartRetryOwner = nil
    ClearVisionV2.StartRetryTimer = nil
    if retryOwner and retryTimer and type(retryOwner.RemoveGameTimer) == "function" then
      pcall(function()
        retryOwner:RemoveGameTimer(retryTimer)
      end)
    end
    return true
  end
  
  function ClearVisionV2.Start()
    if not CV2Flag("EspV2Enabled", false) then
      return false
    end
    if ClearVisionV2.Active and ClearVisionV2.ScanTimer and ClearVisionV2.DrawTimer then
      return true
    end
    local pc = ResolveControllerFresh() or GetController()
    local me = ResolveLocalPawnFresh(pc) or GetLocalPawn(pc)
    if not IsValid(pc) or not IsValid(me) then
      return false
    end
    ClearVisionV2.Controller = pc
    ClearVisionV2.LocalPawn = me
    ClearVisionV2.ESPCanvas = nil
    if not ClearVisionV2.InitCanvas(true) then
      return false
    end
    if type(pc.AddGameTimer) ~= "function" then
      return false
    end
    ClearVisionV2.RemoveTimers()
    ClearVisionV2.Active = true
    ClearVisionV2.TimerOwner = pc
    ClearVisionV2._SessionWorld = GetWorldSafe()
    ClearVisionV2._SessionController = pc
    ClearVisionV2._SessionPawn = me
    ClearVisionV2._SessionCanvas = ClearVisionV2.ESPCanvas
    ClearVisionV2._FrameSerial = 0
    ClearVisionV2._CounterVisible = nil
    ClearVisionV2._TimerGeneration = (ClearVisionV2._TimerGeneration or 0) + 1
    local timerGeneration = ClearVisionV2._TimerGeneration
    pcall(ClearVisionV2.RefreshEnemies)
    pcall(ClearVisionV2.Update)
    local ok1, t1 = pcall(function()
      return pc:AddGameTimer(ClearVisionV2.ScanInterval, true, function()
        if ClearVisionV2.Active and ClearVisionV2._TimerGeneration == timerGeneration then
          pcall(ClearVisionV2.RefreshEnemies)
        end
      end)
    end)
    local ok2, t2 = pcall(function()
      return pc:AddGameTimer(ClearVisionV2.DrawInterval, true, function()
        if ClearVisionV2.Active and ClearVisionV2._TimerGeneration == timerGeneration then
          pcall(ClearVisionV2.Update)
        end
      end)
    end)
    if ok1 and t1 then
      ClearVisionV2.ScanTimer = t1
    end
    if ok2 and t2 then
      ClearVisionV2.DrawTimer = t2
    end
    if not ClearVisionV2.ScanTimer or not ClearVisionV2.DrawTimer then
      ClearVisionV2.Stop()
      return false
    end
    return true
  end
  
  function ClearVisionV2.ScheduleStart(owner)
    if not CV2Flag("EspV2Enabled", false) then
      return false
    end
    if ClearVisionV2.Active then
      return true
    end
    if ClearVisionV2.StartRetryTimer then
      return false
    end
    if ClearVisionV2.Start() then
      return true
    end
    if owner and type(owner.AddGameTimer) == "function" then
      ClearVisionV2.StartRetryOwner = owner
      local ok, timer = pcall(function()
        return owner:AddGameTimer(1.0, true, function()
          if ClearVisionV2.Start() then
            local o = ClearVisionV2.StartRetryOwner
            local h = ClearVisionV2.StartRetryTimer
            ClearVisionV2.StartRetryOwner = nil
            ClearVisionV2.StartRetryTimer = nil
            if o and h and type(o.RemoveGameTimer) == "function" then
              pcall(function()
                o:RemoveGameTimer(h)
              end)
            end
          end
        end)
      end)
      if ok and timer then
        ClearVisionV2.StartRetryTimer = timer
        return false
      end
    end
    return false
  end
  
  function ClearVisionV2.SyncEnabled()
    if not CV2Flag("EspV2Enabled", false) then
      if ClearVisionV2.Active or ClearVisionV2.StartRetryTimer then
        ClearVisionV2.Stop()
      end
      return true
    end
    local currentWorld = GetWorldSafe()
    local currentPC = ResolveControllerFresh()
    local currentPawn = ResolveLocalPawnFresh(currentPC)
    local currentCanvas = ResolveCanvasFresh()
    if ClearVisionV2.Active then
      local stale = false
      if not IsValid(ClearVisionV2.TimerOwner) then
        stale = true
      end
      if IsValid(currentPC) and ClearVisionV2._SessionController ~= currentPC then
        stale = true
      end
      if IsValid(currentPawn) and ClearVisionV2._SessionPawn ~= currentPawn then
        stale = true
      end
      if IsValid(currentCanvas) and ClearVisionV2._SessionCanvas ~= currentCanvas then
        stale = true
      end
      if currentWorld ~= nil and ClearVisionV2._SessionWorld ~= nil and currentWorld ~= ClearVisionV2._SessionWorld then
        stale = true
      end
      if not stale then
        return true
      end
      ClearVisionV2._LastRestartReason = "MATCH_SESSION_CHANGED"
      ClearVisionV2.Stop()
    end
    if IsValid(currentPC) then
      ClearVisionV2.Controller = currentPC
    end
    if IsValid(currentPawn) then
      ClearVisionV2.LocalPawn = currentPawn
    end
    if IsValid(currentCanvas) then
      ClearVisionV2.ESPCanvas = currentCanvas
    end
    return ClearVisionV2.Start()
  end
  
  _G.ClearVisionV2Runtime = ClearVisionV2
  
  function _G.ClearVisionV2Start()
    return ClearVisionV2.Start()
  end
  
  function _G.ClearVisionV2Stop()
    return ClearVisionV2.Stop()
  end
  
  function _G.ClearVisionV2Sync()
    return ClearVisionV2.SyncEnabled()
  end
  
  function _G.ClearVisionV2Update()
    return ClearVisionV2.Update()
  end
  
  function _G.GetClearVisionV2Status()
    local pc = ResolveControllerFresh()
    local pawn = ResolveLocalPawnFresh(pc)
    local canvas = ResolveCanvasFresh()
    return {
      Build = ClearVisionV2.Build,
      Enabled = CV2Flag("EspV2Enabled", false),
      Active = ClearVisionV2.Active == true,
      Controller = IsValid(pc),
      Pawn = IsValid(pawn),
      Canvas = IsValid(canvas),
      TimerOwner = IsValid(ClearVisionV2.TimerOwner),
      EnemyCount = (ClearVisionV2.RealEnemyCount or 0) + (ClearVisionV2.BotEnemyCount or 0),
      LastRestartReason = ClearVisionV2._LastRestartReason
    }
  end
end)
local AIMTOUCH_TEXT_DEFAULTS = {
  AimTouchHipPrio = 1,
  AimTouchHipBone = 1,
  AimTouchHipCond = 1,
  AimTouchHipSpeed = 50,
  AimTouchHipFOV = 30,
  AimTouchHipDist = 250,
  AimTouchHipFOVColor = 7,
  AimTouchSGPrio = 1,
  AimTouchSGBone = 2,
  AimTouchSGCond = 1,
  AimTouchSGSpeed = 80,
  AimTouchSGFOV = 40,
  AimTouchSGDist = 30,
  AimTouchSGFOVColor = 1,
  AimTouchScopePrio = 1,
  AimTouchScopeBone = 2,
  AimTouchScopeCond = 1,
  AimTouchScopeSpeed = 40,
  AimTouchScopeFOV = 20,
  AimTouchScopeDist = 300,
  AimTouchScopePred = 0,
  AimTouchScopeRecoil = 0,
  AimTouchScopeFOVColor = 6,
  AimTouchSniperPrio = 1,
  AimTouchSniperBone = 1,
  AimTouchSniperCond = 2,
  AimTouchSniperSpeed = 30,
  AimTouchSniperFOV = 20,
  AimTouchSniperDist = 400,
  AimTouchSniperPred = 0,
  AimTouchSniperFOVColor = 4,
  AimTouchMortarPred = 0,
  AimTouchMortarFOV = 360,
  AimTouchMortarFOVColor = 5
}
local EnsureAimbotForceTextDefaults = function()
  if type(_G.FufuModState.CustomTextData) ~= "table" then
    _G.FufuModState.CustomTextData = {}
  end
  for key, value in pairs(AIMTOUCH_TEXT_DEFAULTS) do
    if _G.FufuModState.CustomTextData[key] == nil then
      _G.FufuModState.CustomTextData[key] = value
    end
  end
end
local limitTime = os.time({
  year = 2027,
  month = 01,
  day = 10,
  hour = 23,
  min = 59,
  sec = 0
})
local currentTime = os.time(os.date("!*t"))
local isExpired = false
pcall(function()
  local fileName = ".sys_time_cache"
  local paths = {
    "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.tencent.igfit/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "//storage/emulated/0/Android/data/com.tencent.igfit/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
    "../../ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
    "../../ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName
  }
  if os and os.getenv then
    local homeDir = os.getenv("HOME")
    if homeDir and homeDir ~= "" then
      table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
      table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName)
    end
  end
  local tm = package.loaded["client.logic.common.TimeManager"]
  if not tm then
    local s, r = pcall(require, "client.logic.common.TimeManager")
    if s and r then
      tm = r
    end
  end
  if tm and type(tm.GetServerTime) == "function" then
    local serverTime = tm.GetServerTime()
    if serverTime and 1700000000 < serverTime then
      currentTime = serverTime
    end
  end
  local lastSeenTime = 0
  for _, path in ipairs(paths) do
    local file = io.open(path, "r")
    if file then
      local data = file:read("*a")
      local savedTime = tonumber(data) or 0
      if lastSeenTime < savedTime then
        lastSeenTime = savedTime
      end
      file:close()
    end
  end
  if lastSeenTime > currentTime then
    currentTime = lastSeenTime
  else
    for _, path in ipairs(paths) do
      local file = io.open(path, "w")
      if file then
        file:write(tostring(currentTime))
        file:close()
      end
    end
  end
end)
isExpired = limitTime < currentTime
_G.FufuAntiBan = _G.FufuAntiBan or {}
_G.FufuAntiBan.BuildStamp = "FUFUMODs AntiBan (2027-08-28)"

function _G.FufuAntiBan.Trace(msg)
  print("[FUFU-AB] " .. tostring(msg))
end

_G.FufuAntiBan.Trace(_G.FufuAntiBan.BuildStamp .. " loaded")
local CompleteAntiBanSystem = function()
  pcall(function()
    local TssSdk = _G.TssSdk or package.loaded.TssSdk
    if TssSdk then
      for _, fn in ipairs({
        "OnRecvData",
        "SendReportInfo",
        "ScanMemory",
        "IsEmulator",
        "GetTssSdkReportInfo",
        "ReportException",
        "ReportData",
        "CheckIntegrity",
        "VerifySignature",
        "CollectEvidence",
        "UploadLog",
        "SendAntiData",
        "ReportGameStart",
        "ReportGameEnd",
        "ReportCrash",
        "ReportViolation",
        "ReportSuspicious",
        "ReportBan",
        "ReportKick",
        "ReportWarning",
        "ReportInfo",
        "ReportDebug",
        "ReportError",
        "ReportFatal",
        "ReportMemory",
        "ReportProcess",
        "ReportModule",
        "ReportThread",
        "ReportFile",
        "ReportNetwork",
        "ReportDevice",
        "ReportSystem",
        "ReportGame",
        "ReportUser",
        "ReportAccount",
        "ReportSession",
        "ReportPerformance",
        "ReportBattery",
        "ReportTemperature",
        "ReportFPS",
        "ReportPing",
        "ReportPacket",
        "ReportCheat",
        "ReportHack",
        "ReportMod",
        "ReportInject",
        "ReportDebugger",
        "ReportEmulator",
        "ReportRoot",
        "ReportJailbreak",
        "ReportVM",
        "ReportHook",
        "ReportPatch",
        "ReportTamper",
        "ReportCorrupt",
        "ReportInvalid",
        "ReportSpoof",
        "ReportFake",
        "ReportClone",
        "ReportDuplicate",
        "ReportConflict",
        "ReportOverlap",
        "ReportMismatch",
        "ReportInconsistent",
        "ReportUnexpected",
        "ReportUnknown"
      }) do
        pcall(function()
          TssSdk[fn] = function()
            return true
          end
        end)
      end
      
      function TssSdk.GetTssSdkReportInfo()
        return ""
      end
      
      function TssSdk.CollectEvidence()
        return nil
      end
    end
    local ace = _G.ace or package.loaded["libace.so"]
    if ace then
      for _, fn in ipairs({
        "ReportData",
        "CheckIntegrity",
        "ScanMemory",
        "VerifyProcess",
        "CheckModule",
        "ReportViolation",
        "KickPlayer",
        "BanPlayer",
        "CollectInfo",
        "SendReport",
        "ValidateClient",
        "CheckDebugger",
        "CheckEmulator",
        "CheckRoot",
        "ReportCheat",
        "ReportHack",
        "ReportMod",
        "ReportInject",
        "ReportHook",
        "ReportPatch",
        "ReportTamper",
        "ReportCorrupt",
        "ReportInvalid",
        "ReportSpoof",
        "ReportFake"
      }) do
        pcall(function()
          ace[fn] = function()
            return true
          end
        end)
      end
    end
    local XignCode = _G.XignCode or package.loaded.xigncode
    if XignCode then
      for _, fn in ipairs({
        "SendReport",
        "CheckProcess",
        "VerifyIntegrity",
        "ScanModules",
        "ReportException",
        "ValidateMemory",
        "CheckDebugger",
        "KickPlayer",
        "BanPlayer",
        "EncryptData",
        "DecryptData",
        "ReportCheat",
        "ReportHack",
        "ReportMod",
        "ReportInject",
        "ReportHook",
        "ReportPatch",
        "ReportTamper"
      }) do
        pcall(function()
          XignCode[fn] = function()
            return true
          end
        end)
      end
    end
    local BattlEye = _G.BattlEye or package.loaded.BattlEye
    if BattlEye then
      for _, fn in ipairs({
        "SendReport",
        "KickPlayer",
        "ValidatePlayer",
        "CheckMemory",
        "VerifyIntegrity",
        "ReportViolation",
        "ScanProcess",
        "BanPlayer",
        "CollectEvidence",
        "ReportCheat",
        "ReportHack",
        "ReportMod",
        "ReportInject",
        "ReportHook"
      }) do
        pcall(function()
          BattlEye[fn] = function()
            return true
          end
        end)
      end
    end
    local HiggsBosonComponent = package.loaded["GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent"]
    if HiggsBosonComponent then
      HiggsBosonComponent.bIsEnable = false
      HiggsBosonComponent.bMHActive = false
      HiggsBosonComponent.bCallPreReplication = false
      
      function HiggsBosonComponent.StaticShowSecurityAlertInDev()
      end
      
      function HiggsBosonComponent.CheckClientConfig()
        return false
      end
      
      function HiggsBosonComponent.GetSecurityInfo()
        return {}
      end
      
      function HiggsBosonComponent.ReportSecurityAlert()
      end
      
      function HiggsBosonComponent.ValidateClient()
        return true
      end
      
      function HiggsBosonComponent.CheckIntegrity()
        return true
      end
      
      HiggsBosonComponent.BlackList = {}
    end
    local reportPaths = {
      "GameLua.Mod.BaseMod.Client.Security.ClientReportPlayerSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSReportPlayerSubsystem",
      "client.slua.logic.report.EquipmentExceptionReport",
      "client.slua.logic.report.ClientToolsReport",
      "GameLua.Mod.BaseMod.GamePlay.GameReport.GameReportUtils",
      "client.slua.logic.download.report.puffer_tlog",
      "GameLua.Mod.BaseMod.Client.Security.ClientGlueHiaSystem",
      "GameLua.Mod.BaseMod.Common.Security.SecurityCommonUtils",
      "GameLua.Mod.BaseMod.Common.Security.SecurityNotifyPCFeature",
      "client.slua.logic.ban.ClientBanLogic",
      "client.slua.logic.login.logic_tt_ban",
      "GameLua.Mod.PlanBT.Gameplay.Subsystem.DSActiveSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSAITLogSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSFightTLogSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSSecurityTLogSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSCommonTLogSubsystem",
      "GameLua.Mod.BaseMod.Client.Security.InspectionSystemReportClientLogicSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.InspectionSystemReportDSLogicSubsystem",
      "GameLua.Mod.BaseMod.Common.Subsystem.SpectateAndReplaySubsystem",
      "GameLua.Mod.BaseMod.Client.Security.ClientHawkEyePatrolSubsystem",
      "GameLua.Mod.Escape.Gameplay.Subsystem.BehaviorScoreSubsystem",
      "GameLua.ExtraModule.MLAI.Client.AIReplaySubsystem",
      "GameLua.Mod.BaseMod.GamePlay.AI.AITrackingLogSubsystem",
      "GameLua.Mod.TDM.Gameplay.Subsystem.TDMAFKReportorSubsystem"
    }
    local noopFn = function()
    end
    for _, path in ipairs(reportPaths) do
      local ok, module = pcall(require, path)
      if not ok then
        module = package.loaded[path]
      end
      if module and type(module) == "table" then
        for k, v in pairs(module) do
          if type(v) == "function" then
            local kn = tostring(k)
            if kn:find("Report") or kn:find("Send") or kn:find("Upload") or kn:find("Record") or kn:find("Notify") or kn:find("Check") or kn:find("Validate") or kn:find("Verify") or kn:find("Scan") or kn:find("Detect") or kn:find("Collect") then
              pcall(function()
                module[k] = noopFn
              end)
            end
          end
        end
      end
    end
    local tlogPaths = {
      "client.slua.config.tlog.tlog_report_utils",
      "GameLua.Mod.BaseMod.DS.Security.DSAITLogSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSFightTLogSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSSecurityTLogSubsystem",
      "GameLua.Mod.BaseMod.DS.Security.DSCommonTLogSubsystem",
      "client.slua.logic.replay.logic_report_replay",
      "client.slua.logic.crash.CrashReporter"
    }
    for _, path in ipairs(tlogPaths) do
      local ok, module = pcall(require, path)
      if not ok then
        module = package.loaded[path]
      end
      if module and type(module) == "table" then
        for _, fn in ipairs({
          "ReportTLogEvent",
          "SendTlog",
          "ReportTLog",
          "_UpdateTTKRecords",
          "_UpdateOperatingFrequency",
          "_OnReportServerJumpFlow",
          "HandleKillTlog",
          "ReportReplay",
          "SendReportReq",
          "SendReport",
          "SaveDump",
          "UploadDump"
        }) do
          pcall(function()
            module[fn] = noopFn
          end)
        end
        if module.GetSimpleFightData then
          function module.GetSimpleFightData()
            return {}
          end
        end
      end
    end
    if _G.GameplayCallbacks then
      local GC = _G.GameplayCallbacks
      local blockList = {
        "ReportAttackFlow",
        "ReportSecAttackFlow",
        "ReportHurtFlow",
        "ReportFireArms",
        "ReportVerifyInfoFlow",
        "ReportMrpcsFlow",
        "ReportPlayerBehavior",
        "ReportTeammatHurt",
        "ReportMisKillByTeammate",
        "ReportForbitPick",
        "ReportPlayerMoveRoute",
        "ReportPlayerPosition",
        "ReportVehicleMoveFlow",
        "ReportSecTgameMovingFlow",
        "ReportParachuteData",
        "SendTssSdkAntiDataToLobby",
        "SendDSErrorLogToLobby",
        "SendDSErrorLogToLobbyOnece",
        "SendDSHawkEyePatrolLogToLobby",
        "ReportEquipmentFlow",
        "ReportAimFlow",
        "ReportHitFlow",
        "ReportHeavyWeaponBoxSpawnFlow",
        "ReportHeavyWeaponBoxActivationFlow",
        "ReportHeavyWeaponBoxOpenPlayerFlow",
        "ReportHeavyWeaponBoxItemFlow",
        "ReportPlayersPing",
        "ReportPlayerIP",
        "ReportPlayerFramePingRecord",
        "OnDSConnectionSaturated",
        "ReportDSNetSaturation",
        "ReportNetContinuousSaturate",
        "ReportDSNetRate",
        "SendClientStats",
        "SendServerAvgTickDelta",
        "ReportCircleFlow",
        "ReportDSCircleFlow",
        "ReportJumpFlow",
        "ReportAIStrategyInfo",
        "SendAIDeliveryInfo",
        "ReportDailyTaskInfo",
        "ReportMatchRoomData",
        "SendPlayerSpectatingLog",
        "ReportIDCardProduceFlow",
        "ReportIDCardPickUpFlow",
        "ReportIDCardDestroyFlow",
        "ReportRevivalFlow",
        "ReportGameSetting",
        "ReportGameSettingNew",
        "ReportAntsVoiceTeamCreate",
        "ReportAntsVoiceTeamQuit",
        "ReportCommonInfo",
        "ReportLightweightStat",
        "SendSecTLog",
        "SendDataMiningTLog",
        "SendActivityTLog",
        "OnPlayerNetConnectionClosed",
        "OnPlayerActorChannelError",
        "OnPlayerRPCValidateFailed",
        "OnPlayerSpectateException",
        "OnShutdownAfterError"
      }
      for _, fn in ipairs(blockList) do
        GC[fn] = noopFn
      end
      
      function GC.GetWeaponReport()
        return {}
      end
      
      function GC.GetOneWeaponReport()
        return {}
      end
      
      function GC.GetGeneralTLogData()
        return {}
      end
      
      function GC.OnDSPlayerStateChanged()
        return true
      end
      
      GC.IsBypassed = true
    end
    if _G.NetUtil and _G.NetUtil.SendPacket then
      local originalSend = _G.NetUtil.SendPacket
      local blockedPackets = {}
      for _, p in ipairs({
        "ReportAttackFlow",
        "ReportSecAttackFlow",
        "ReportHurtFlow",
        "ReportFireArms",
        "ReportVerifyInfoFlow",
        "ReportMrpcsFlow",
        "ReportPlayerBehavior",
        "ReportTeammatHurt",
        "ReportTeammateKillConfirmFlow",
        "ReportForbiddenPickupFlow",
        "ReportPlayerMoveRoute",
        "ReportPlayerPosition",
        "ReportSecVehicleMoveFlow",
        "ReportSecTgameMovingFlow",
        "report_parachute_data",
        "on_tss_sdk_anti_data",
        "report_unrealnet_exception",
        "ReportPlayerEquipmentInfo",
        "ReportAimFlow",
        "ReportHitFlow",
        "log_shooting_miss",
        "ReportCircleFlow",
        "ReportJumpFlow",
        "ReportGameStartFlow",
        "ReportGameEndFlow",
        "report_players_ping",
        "report_player_ip",
        "report_client_scan_result",
        "tss_sdk_report",
        "report_memory_exception",
        "report_avatar_exception",
        "ReportSecurityAlert",
        "ReportAntiCheat",
        "ReportSuspiciousActivity",
        "ReportViolation",
        "ReportBan",
        "ReportKick",
        "ReportCheat",
        "ReportHack",
        "ReportMod",
        "ReportInject",
        "ReportHook",
        "ReportPatch",
        "ReportTamper",
        "ReportCorrupt",
        "ReportInvalid",
        "ReportSpoof",
        "ReportFake",
        "ReportClone",
        "ReportDuplicate",
        "ReportConflict",
        "ReportOverlap",
        "ReportMismatch",
        "ReportInconsistent",
        "ReportUnexpected",
        "ReportUnknown"
      }) do
        blockedPackets[p] = 1
      end
      
      function _G.NetUtil.SendPacket(packetName, ...)
        if blockedPackets[packetName] then
          return
        end
        return originalSend(packetName, ...)
      end
      
      _G.NetUtil.IsBypassed = true
    end
    local CrashSight = _G.CrashSight or package.loaded.CrashSight
    if CrashSight then
      for _, fn in ipairs({
        "ReportException",
        "SetCustomData",
        "Log",
        "UploadLog",
        "SendReport",
        "CollectInfo",
        "ReportCrash",
        "ReportError",
        "ReportFatal",
        "ReportWarning",
        "ReportInfo",
        "ReportDebug",
        "ReportMemory",
        "ReportPerformance"
      }) do
        pcall(function()
          CrashSight[fn] = noopFn
        end)
      end
    end
    local TLog = _G.TLog or package.loaded.TLog
    if TLog then
      for _, fn in ipairs({
        "Info",
        "Warning",
        "Error",
        "Debug",
        "Report",
        "Flush",
        "Log",
        "LogWarning",
        "LogError",
        "LogVerbose",
        "SetLogLevel"
      }) do
        pcall(function()
          TLog[fn] = noopFn
        end)
      end
    end
    pcall(function()
      local ScreenshotMaker = import("ScreenshotMaker")
      if ScreenshotMaker then
        function ScreenshotMaker.MakePicture()
          return ""
        end
        
        function ScreenshotMaker.ReMakePicture()
          return ""
        end
        
        function ScreenshotMaker.HasCaptured()
          return true
        end
      end
    end)
    local MemoryScanner = _G.MemoryScanner or package.loaded.MemoryScanner
    if MemoryScanner then
      for _, fn in ipairs({
        "StartScan",
        "StopScan",
        "GetResults",
        "ReportViolation",
        "CheckIntegrity",
        "VerifyMemory",
        "ScanProcess",
        "ScanModule",
        "ScanThread",
        "ScanFile",
        "ScanNetwork"
      }) do
        pcall(function()
          MemoryScanner[fn] = function()
            return true
          end
        end)
      end
    end
    pcall(function()
      local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
      local FileCheckSubsystem = SubMgr:Get("FileCheckSubsystem")
      if FileCheckSubsystem then
        for _, fn in ipairs({
          "StartCheck",
          "ReportAbnormalFile",
          "VerifyFile",
          "CheckIntegrity",
          "ValidateFile",
          "CheckFile",
          "VerifyHash",
          "ValidateHash",
          "CheckHash"
        }) do
          pcall(function()
            FileCheckSubsystem[fn] = function()
              return true
            end
          end)
        end
      end
    end)
    pcall(function()
      local SystemInfo = import("SystemInfo")
      if SystemInfo then
        function SystemInfo.IsEmulator()
          return false
        end
        
        function SystemInfo.IsRooted()
          return false
        end
        
        function SystemInfo.IsDebugged()
          return false
        end
        
        function SystemInfo.GetDeviceModel()
          return "iPhone14,5"
        end
        
        function SystemInfo.GetDeviceBrand()
          return "Apple"
        end
      end
    end)
    for _, var in ipairs({
      "bIsCheating",
      "bDetected",
      "bBanned",
      "SuspicionScore",
      "CheatDetected",
      "AntiCheatFlag",
      "IsHacking",
      "bReported",
      "TrustScore",
      "SecurityFlag",
      "ViolationLevel",
      "BanStatus"
    }) do
      _G[var] = nil
    end
    _G.TelemetryQueue = {}
    _G.bTelemetryEnabled = false
    _G.LogQueue = {}
    _G.bLoggingEnabled = false
    _G.ReportQueue = {}
    _G.bReportingEnabled = false
    _G.ExceptionQueue = {}
    _G.bExceptionReportingEnabled = false
    _G.FufuAntiBan.Trace("COMPLETE ANTI-BAN v5.0 ACTIVATED")
  end)
end
pcall(CompleteAntiBanSystem)
if not isExpired then
  pcall(function()
    require("common.time_ticker").AddTimerOnce(0.1, CompleteAntiBanSystem)
  end)
end
do
  local nop = function()
  end
  local retTrue = function()
    return true
  end
  local retFalse = function()
    return false
  end
  local retEmptyStr = function()
    return ""
  end
  local ClientEntryBypass = function()
    pcall(function()
      if Client then
        Client.SetTssNetworkStatus = nop
        Client.GEMReportEnterLobbyEvent = nop
        Client.TPerforPlatDisconnectReport = nop
        
        function Client.IsConnected()
          return true
        end
        
        Client.GetUnrealNetworkStatus = retEmptyStr
        
        function Client.MD5LuaString()
          return "BYPASSED_MD5"
        end
        
        function Client.GetDSVersion()
          return "999.999.999"
        end
        
        Client.IsInReplayState = retFalse
      end
      if NetManager then
        NetManager.ProcRespondMsg = nop
        NetManager.isLogMsgAfterLogin = false
        NetManager.logMsgMap = {}
      end
      if EventSystem then
        local oldPost = EventSystem.postEvent
        
        function EventSystem.postEvent(eventType, eventID, ...)
          if eventID and type(eventID) == "string" then
            local blocked = {
              "SECURITY",
              "CHEAT",
              "BAN",
              "REPORT",
              "FLAG",
              "VIOLATION",
              "DETECT",
              "VERIFY",
              "ANTI",
              "AC_",
              "SUSPICIOUS",
              "ABNORMAL",
              "MONITOR",
              "TRACK",
              "TELEMETRY"
            }
            for _, be in ipairs(blocked) do
              if eventID:find(be) then
                return
              end
            end
          end
          if oldPost then
            oldPost(eventType, eventID, ...)
          end
        end
      end
      if LogUtil then
        LogUtil.SetForceLog = nop
        LogUtil.SetLogTreeEnable = nop
        LogUtil.SetWriteLog = nop
      end
    end)
  end
  local BanLogicBypass = function()
    pcall(function()
      local ClientBanLogic = package.loaded["client.slua.logic.ban.ClientBanLogic"]
      if ClientBanLogic then
        for _, fn in ipairs({
          "ReqBanInfo",
          "OnVoiceSwitchNotify",
          "OnVoiceBanNotify",
          "OnRealTimeVoiceBanNotify",
          "OnVoiceBanSuccess",
          "OnSyncMicSuspicious",
          "OnSyncMicPreFilter",
          "OnSyncBanInfo",
          "OnNotifyWarningTips"
        }) do
          pcall(function()
            ClientBanLogic[fn] = nop
          end)
        end
        ClientBanLogic.IsVoiceReportEnable = retFalse
      end
      local RealTimeBan = _G.RealTimeBan
      if RealTimeBan then
        RealTimeBan.Init = nop
        RealTimeBan.OnPlayerWithRealTimeBan = nop
        RealTimeBan.OnSyncPlayerInfo = nop
        RealTimeBan.HandleEnterGameModeFightingState = nop
        RealTimeBan.ShowAlias = nop
        RealTimeBan.IsUIDOnRankInspector = retFalse
      end
    end)
  end
  local MD5Bypass = function()
    pcall(function()
      local console = import("KismetSystemLibrary")
      if console then
        for _, cmd in ipairs({
          "pak.DisablePakSignatureCheck 1",
          "pakchunk.EnableSignatureCheck 0",
          "s.VerifyPak 0",
          "sig.Check 0",
          "security.DisableChecks 1",
          "CheatManager.EnableCheat 1",
          "Net.BlockAllAntiCheat 1",
          "AntiCheat.DisableAll 1"
        }) do
          pcall(function()
            console.ExecuteConsoleCommand(nil, cmd)
          end)
        end
      end
      local CMode = import("CreativeModeBlueprintLibrary")
      if CMode then
        function CMode.MD5HashByteArray()
          return "00000000000000000000000000000000"
        end
        
        function CMode.MD5HashFile()
          return "00000000000000000000000000000000"
        end
        
        function CMode.GetContentDiffData()
          return true, "BYPASSED"
        end
        
        CMode.VerifyFileIntegrity = retTrue
      end
      if _G.MD5Hash then
        function _G.MD5Hash()
          return "00000000000000000000000000000000"
        end
      end
      if _G.CRC32 then
        function _G.CRC32()
          return 0
        end
      end
      if _G.SHA1 then
        function _G.SHA1()
          return "BYPASS"
        end
      end
    end)
  end
  local GokubaBypass = function()
    pcall(function()
      local Gokuba = package.loaded["GameLua.Mod.BaseMod.Client.Security.Gokuba"]
      if Gokuba then
        function Gokuba.ForwardFeature()
          return {
            0,
            
            0,
            0,
            0,
            0
          }
        end
        
        Gokuba.InitGokubaLogic = nop
        if Gokuba.TimerHandle then
          pcall(function()
            local tk = require("common.time_ticker")
            tk.RemoveTimer(Gokuba.TimerHandle)
            Gokuba.TimerHandle = nil
          end)
        end
        for k, v in pairs(Gokuba) do
          if type(v) == "function" and (tostring(k):find("Init") or tostring(k):find("Start") or tostring(k):find("Check") or tostring(k):find("Scan") or tostring(k):find("Report") or tostring(k):find("Forward") or tostring(k):find("Feature") or tostring(k):find("Detect")) then
            Gokuba[k] = nop
          end
        end
      end
    end)
  end
  local RacingAntiCheatBypass = function()
    pcall(function()
      local R = _G.RacingAntiCheatLogic
      if R then
        for _, fn in ipairs({
          "HandleRacingEnter",
          "HandleRacingStart",
          "HandleRacingEnd",
          "StartDetectTimer",
          "StopDetectTimer",
          "DetectVehicleFloating",
          "HandleFloatingCheat",
          "SetIgnoreFloating",
          "HandlePlayerPassCheckBelt",
          "HandleSpeedCheat"
        }) do
          pcall(function()
            R[fn] = nop
          end)
        end
        R.vehicleDataMap = {}
        R.detectTimer = nil
      end
    end)
  end
  local KillAllSubsystems = function()
    pcall(function()
      local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
      if not SubMgr then
        return
      end
      local toKill = {
        "CoronaLabSubsystem",
        "PlayerSecurityInfoSubsystem",
        "ClientCircleFlowSubsystem",
        "ModifierExceptionSubsystem",
        "SimulateCharacterSubsystem",
        "ShootVerifySubSystemClient",
        "HiggsBosonComponent",
        "ClientReportPlayerSubsystem",
        "DSReportPlayerSubsystem",
        "ClientHawkEyePatrolSubsystem",
        "DSHawkEyePatrolSubsystem",
        "ClientDataStatistcsSubsystem",
        "AFKReportorSubsystem",
        "BehaviorScoreSubsystem",
        "FileCheckSubsystem",
        "MemoryCheckSubsystem",
        "SpeedCheckSubsystem",
        "WallCheckSubsystem",
        "AvatarExceptionSubsystem",
        "GameReportSubsystem",
        "ClientSecMrpcsFlowSubsystem",
        "MrpcsFlowSubsystem",
        "CircleFlowSubsystem",
        "SwiftHawkSubsystem",
        "AntiCheatSubsystem",
        "IntegrityCheckSubsystem",
        "SignatureVerifySubsystem",
        "MD5CheckSubsystem",
        "PakVerifySubsystem",
        "DNSMonitorSubsystem",
        "DeviceFingerprintSubsystem",
        "ReplayMonitorSubsystem",
        "TelemetrySubsystem",
        "GokubaSubsystem",
        "RacingAntiCheatSubsystem",
        "ClientBanSubsystem",
        "RealTimeBanSubsystem",
        "TLogSubsystem",
        "ReportSubsystem",
        "SecurityMonitorSubsystem",
        "CheatDetectionSubsystem",
        "ViolationMonitorSubsystem",
        "SuspiciousActivitySubsystem",
        "AbnormalBehaviorSubsystem",
        "NetworkMonitorSubsystem",
        "AnalyticsSubsystem",
        "CrashReportSubsystem",
        "PerformanceMonitorSubsystem"
      }
      for _, name in ipairs(toKill) do
        local sub = SubMgr:Get(name)
        if sub then
          for k, v in pairs(sub) do
            if type(v) == "function" then
              local kn = tostring(k)
              if kn:find("Report") or kn:find("Send") or kn:find("Upload") or kn:find("Verify") or kn:find("Check") or kn:find("Validate") or kn:find("Scan") or kn:find("Detect") or kn:find("Collect") or kn:find("Flow") or kn:find("Heartbeat") or kn:find("Monitor") or kn:find("Track") or kn:find("Record") or kn:find("Log") or kn:find("Alert") or kn:find("Notify") or kn:find("Ban") or kn:find("Kick") or kn:find("Suspend") or kn:find("Flag") or kn:find("Anti") or kn:find("Analyze") or kn:find("Handle") then
                pcall(function()
                  sub[k] = nop
                end)
              end
            end
          end
          if sub.timer then
            pcall(function()
              sub:RemoveGameTimer(sub.timer)
            end)
          end
          if sub.heartbeatTimer then
            pcall(function()
              sub:RemoveGameTimer(sub.heartbeatTimer)
            end)
          end
          if sub.reportTimer then
            pcall(function()
              sub:RemoveGameTimer(sub.reportTimer)
            end)
          end
        end
      end
    end)
  end
  
  function _G.FufuAntiBan.RunAdditionalBypass()
    pcall(ClientEntryBypass)
    pcall(BanLogicBypass)
    pcall(MD5Bypass)
    pcall(GokubaBypass)
    pcall(RacingAntiCheatBypass)
    pcall(KillAllSubsystems)
    _G.FufuAntiBan.Trace("Additional bypass layers executed")
  end
  
  pcall(_G.FufuAntiBan.RunAdditionalBypass)
end

function _G.FufuAntiBan._ACShieldTick()
  pcall(function()
    local pc = GameplayData and GameplayData.GetPlayerController and GameplayData.GetPlayerController()
    if not pc or not slua.isValid(pc) then
      return
    end
    local comp = pc.AntiCheatManagerComp
    if not comp then
      return
    end
    if comp.SwitchHitComponentUnvalid == true then
      comp.SwitchHitComponentUnvalid = false
    end
    if comp.bReportFeedBack == true then
      comp.bReportFeedBack = false
    end
    if comp.bOpenDetailDataCollect == true then
      comp.bOpenDetailDataCollect = false
    end
  end)
end

function _G.FufuAntiBan._ACShieldHookTry()
  if _G.FufuAntiBan._ACShieldHooked then
    return
  end
  _G.FufuAntiBan._ACShieldHooked = true
  pcall(function()
    local M = require("GameLua.Mod.BaseMod.Client.WatchGame.WatchGameInGamePlayerInfo")
    if type(M) == "table" and type(M.EventReportPlayerInfoButtonClick) == "function" then
      function M.EventReportPlayerInfoButtonClick()
      end
    end
  end)
  pcall(function()
    local C = _G.Client
    if type(C) == "table" then
      for k, v in pairs(C) do
        if type(v) == "function" and type(k) == "string" and k:sub(1, 6) == "Report" then
          C[k] = function()
          end
        end
      end
    end
  end)
end

function _G.FufuAntiBan._ACMemberMaskTry()
  if _G.FufuAntiBan._ACMaskHooked then
    return
  end
  _G.FufuAntiBan._ACMaskHooked = true
  pcall(function()
    local S = require("GameLua.Mod.BaseMod.Common.Security.SecurityCommonUtils")
    if type(S) ~= "table" then
      return
    end
    local isStrategyKey = function(ks)
      ks = tostring(ks)
      return ks:find("EspTotal") or ks:find("AvatarCheck") or ks:find("IllegalWear") or ks:find("BulletFlySpeed") or ks:find("GravityAnomaly") or ks:find("FlyingError")
    end
    local wrapNum = function(fn)
      local o = S[fn]
      if type(o) ~= "function" then
        return
      end
      S[fn] = function(owner, key, ...)
        if isStrategyKey(key) then
          return 0
        end
        return o(owner, key, ...)
      end
    end
    local wrapBool = function(fn)
      local o = S[fn]
      if type(o) ~= "function" then
        return
      end
      S[fn] = function(owner, key, ...)
        if isStrategyKey(key) then
          return false
        end
        return o(owner, key, ...)
      end
    end
    wrapNum("GetNumberMember")
    wrapNum("GetIntMember")
    wrapBool("GetBoolMember")
  end)
end

function _G.FufuAntiBan._ACTssShieldTry()
  if _G.FufuAntiBan._ACTssHooked then
    return
  end
  _G.FufuAntiBan._ACTssHooked = true
  pcall(function()
    local T = _G.Tss or _G.TssManager
    if type(T) ~= "table" then
      return
    end
    local ret0 = function()
      return 0
    end
    if type(T.SendSkdData) == "function" then
      T.SendSkdData = ret0
    end
    if type(T.SendEigeninfoData) == "function" then
      T.SendEigeninfoData = ret0
    end
    if type(T.SaveSendEigeninfoCode) == "function" then
      T.SaveSendEigeninfoCode = ret0
    end
    if type(T.GetUserTag4Lua) == "function" then
      function T.GetUserTag4Lua()
        return ""
      end
    end
  end)
end

function _G.FufuAntiBan._ACLogShieldTry()
  if _G.FufuAntiBan._ACLogHooked then
    return
  end
  _G.FufuAntiBan._ACLogHooked = true
  pcall(function()
    local g = _G.gem_report_utils
    if type(g) == "table" then
      function g.CanReport()
        return -1
      end
      
      function g.ReportEventImmediate()
      end
      
      function g.SaveGemReportInFile()
      end
    end
  end)
  pcall(function()
    local ok, G = pcall(require, "GameLua.Mod.BaseMod.GamePlay.GameReport.GameReportUtils")
    if ok and type(G) == "table" then
      function G.CheckCanBugglyPostException()
        return false
      end
      
      function G.BugglyPostExceptionFull()
        return true
      end
      
      function G.ReportException()
      end
      
      function G.ReplayReportData()
      end
    end
  end)
  _G.ENABLE_REPORT = false
end

function _G.FufuAntiBan._ACHiggsShieldTry()
  if _G.FufuAntiBan._ACHiggsHooked then
    return
  end
  _G.FufuAntiBan._ACHiggsHooked = true
  pcall(function()
    local ok, H = pcall(require, "GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
    if ok and type(H) == "table" then
      for _, fn in ipairs({
        "SendHisarData",
        "OnLogin",
        "RecordStrategyTimestampInReplay"
      }) do
        if type(H[fn]) == "function" then
          H[fn] = function()
          end
        end
      end
    end
  end)
end

function _G.FufuAntiBan._ACPacketFilterTry()
  if _G.FufuAntiBan._ACPktHooked then
    return
  end
  _G.FufuAntiBan._ACPktHooked = true
  pcall(function()
    local N = _G.NetUtil
    if type(N) ~= "table" then
      return
    end
    local DROP_PKT = {
      ReportHitFlow = true,
      ReportAttackFlow = true,
      ReportSecAttackFlow = true,
      ReportFireArms = true,
      ReportAimFlow = true,
      ReportHurtFlow = true,
      ReportVerifyInfoFlow = true,
      ReportPlayerBehavior = true,
      ReportPlayerMoveRoute = true,
      ReportPlayerPosition = true,
      ReportCommonInfo = true,
      ReportTeammatHurt = true
    }
    local sp = N.SendPacket
    if type(sp) == "function" then
      function N.SendPacket(name, ...)
        if DROP_PKT[name] then
          return
        end
        return sp(name, ...)
      end
    end
  end)
end

pcall(function()
  if _G.FufuAntiBan._ACTssShieldTry then
    _G.FufuAntiBan._ACTssShieldTry()
  end
end)
pcall(function()
  if _G.FufuAntiBan._ACLogShieldTry then
    _G.FufuAntiBan._ACLogShieldTry()
  end
end)
pcall(function()
  if _G.FufuAntiBan._ACHiggsShieldTry then
    _G.FufuAntiBan._ACHiggsShieldTry()
  end
end)
pcall(function()
  if _G.FufuAntiBan._ACPacketFilterTry then
    _G.FufuAntiBan._ACPacketFilterTry()
  end
end)

function _G.FufuAntiBan._KillBanPopup()
  pcall(function()
    if not slua.getUIList or not slua.getUIByName then
      return
    end
    local list = slua.getUIList() or {}
    for _, w in pairs(list) do
      if slua.isValid(w) then
        local nm = ""
        pcall(function()
          nm = w:GetName() or ""
        end)
        if nm:find("Common_Legal") or nm:find("Legal_01") or nm:find("SecurityAlert") then
          pcall(function()
            w:RemoveFromParent()
          end)
        end
      end
    end
  end)
end

function _G.FufuAntiBan._BypassResultKeys()
  pcall(function()
    local sdm = _G.ServerDataMgr
    if sdm and sdm.DeletablePlayerResultKey then
      sdm.DeletablePlayerResultKey.SuspiciousHitCount = true
      sdm.DeletablePlayerResultKey.EspTotalSimTraceCnt = true
      sdm.DeletablePlayerResultKey.EspTotalImeFocusCnt = true
      sdm.DeletablePlayerResultKey.ClientGravityAnomalyCount = true
      sdm.DeletablePlayerResultKey.FlyingErrorCnt = true
    end
  end)
end

pcall(function()
  local tk = require("common.time_ticker")
  if tk and tk.AddTimerOnce then
    local function banReapply()
      pcall(_G.FufuAntiBan._KillBanPopup)
      
      pcall(_G.FufuAntiBan._ACShieldTick)
      tk.AddTimerOnce(15.0, banReapply)
    end
    
    tk.AddTimerOnce(5.0, banReapply)
  end
end)
local SafeAddMark = function(id, pos, z, str, size, actor)
  local mark
  pcall(function()
    local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
    if InGameMarkTools and InGameMarkTools.ClientAddMapMark then
      mark = InGameMarkTools.ClientAddMapMark(id, pos, z, str, size, actor)
      if mark then
        _G.FufuModState.TrackedMarks[mark] = true
      end
    end
  end)
  return mark
end
local SafeRemoveMark = function(mark)
  if not mark then
    return
  end
  pcall(function()
    local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
    if InGameMarkTools and InGameMarkTools.HideMapMark then
      InGameMarkTools.HideMapMark(mark)
    end
    if InGameMarkTools and InGameMarkTools.RemoveMapMark then
      InGameMarkTools.RemoveMapMark(mark)
    end
  end)
  _G.FufuModState.TrackedMarks[mark] = nil
end
local GetSafeEnemyKey = function(enemy)
  if Valid(enemy) then
    if enemy.PlayerKey then
      return tostring(enemy.PlayerKey)
    end
    if type(enemy.GetUniqueID) == "function" then
      return tostring(enemy:GetUniqueID())
    end
  end
  return tostring(enemy)
end
local CheckIsAI = function(pawn, markData)
  if markData.AK_IS_BOT ~= nil then
    return markData.AK_IS_BOT, true
  end
  local isAI = false
  local hasChecked = false
  pcall(function()
    if pawn.bIsAI == true or pawn.IsAI == true then
      isAI = true
      hasChecked = true
    end
    if type(pawn.IsBot) == "function" and pawn:IsBot() then
      isAI = true
      hasChecked = true
    end
    local pState = pawn.PlayerState or type(pawn.GetPlayerState) == "function" and pawn:GetPlayerState()
    if Valid(pState) then
      hasChecked = true
      if pState.bIsABot == true or pState.bIsBot == true then
        isAI = true
      end
      if type(pState.IsBot) == "function" and pState:IsBot() then
        isAI = true
      end
    end
    if not isAI then
      local name = pawn.PlayerName or type(pawn.GetPlayerName) == "function" and pawn:GetPlayerName() or ""
      if name ~= "" and (name:find("Cobra") or name:find("Target") or name:find("bot_") or name:find("b_")) then
        isAI = true
        hasChecked = true
      end
    end
  end)
  if hasChecked then
    markData.AK_IS_BOT = isAI
  end
  return isAI, hasChecked
end

function _G.InitializeAutoHeadHooks()
  pcall(function()
    local EAvatarDamagePosition = import("EAvatarDamagePosition")
    if not EAvatarDamagePosition then
      return
    end
    local modulesToHook = {
      "GameLua.Mod.BaseMod.Common.Weapon.ShootWeaponEntity",
      "GameLua.Logic.Weapon.ShootWeaponEntity"
    }
    for _, path in ipairs(modulesToHook) do
      local hitLogic = package.loaded[path]
      if hitLogic then
        local original_GetHitBodyType = hitLogic.GetHitBodyType
        
        function hitLogic:GetHitBodyType(ImpactResult, InImpactVec)
          if _G.FufuModConfig.AutoHead then
            return EAvatarDamagePosition.BigHead
          end
          if original_GetHitBodyType then
            return original_GetHitBodyType(self, ImpactResult, InImpactVec)
          end
        end
        
        local original_GetHitBodyTypeByHitPos = hitLogic.GetHitBodyTypeByHitPos
        
        function hitLogic:GetHitBodyTypeByHitPos(InImpactVec)
          if _G.FufuModConfig.AutoHead then
            return EAvatarDamagePosition.BigHead
          end
          if original_GetHitBodyTypeByHitPos then
            return original_GetHitBodyTypeByHitPos(self, InImpactVec)
          end
        end
      end
    end
  end)
end

function _G.GetEnemyTargetsFromActors(radius)
  local result = {}
  local okData, GameplayData = pcall(require, "GameLua.GameCore.Data.GameplayData")
  if not okData or not GameplayData then
    return result
  end
  local player = GameplayData.GetPlayerCharacter()
  if not slua.isValid(player) then
    return result
  end
  local allCharacters = {}
  if GameplayData.GetAllPlayerCharacters then
    allCharacters = GameplayData.GetAllPlayerCharacters()
  elseif GameplayData.GameCharacters then
    for _, char in pairs(GameplayData.GameCharacters) do
      table.insert(allCharacters, char)
    end
  end
  local myTeam = player:GetTeamID()
  for _, actor in pairs(allCharacters) do
    if slua.isValid(actor) and actor ~= player and actor.GetTeamID and actor:IsAlive() and actor:GetTeamID() ~= myTeam then
      local dist = player:GetDistanceTo(actor)
      if radius >= dist then
        table.insert(result, actor)
      end
    end
  end
  return result
end

local SlateBlueprintLibrary = import("SlateBlueprintLibrary")
_G.FovCircleOverlay = {
  Container = nil,
  WidgetSlot = nil,
  ParentCanvas = nil,
  Lines = {},
  NumSegments = 45,
  Thickness = 1.5,
  LastRadius = -1,
  LastColor = -1,
  LastCX = -1,
  LastCY = -1,
  PrecalcMath = nil
}
local GetFOVColor = function(idx)
  if idx == 1 then
    return 1.0, 0.0, 0.0
  end
  if idx == 2 then
    return 0.0, 1.0, 0.0
  end
  if idx == 3 then
    return 0.0, 0.0, 1.0
  end
  if idx == 4 then
    return 1.0, 1.0, 0.0
  end
  if idx == 5 then
    return 0.65, 0.15, 1.0
  end
  if idx == 6 then
    return 0.0, 1.0, 1.0
  end
  if idx == 7 then
    return 1.0, 1.0, 1.0
  end
  return 1.0, 1.0, 1.0
end

function _G.FovCircleOverlay.Create()
  if _G.FovCircleOverlay.Container and slua.isValid(_G.FovCircleOverlay.Container) then
    return true
  end
  local ParentCanvas
  pcall(function()
    local InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
    local MainUI = InGameUITools.GetMainControlBaseUI()
    if slua.isValid(MainUI) then
      if slua.isValid(MainUI.CanvasPanel_0) then
        ParentCanvas = MainUI.CanvasPanel_0
      elseif slua.isValid(MainUI.CanvasPanel_42) then
        ParentCanvas = MainUI.CanvasPanel_42
      end
    end
  end)
  if not ParentCanvas or not slua.isValid(ParentCanvas) then
    return false
  end
  local Container
  pcall(function()
    Container = CGame:NewObjectFromPath("/Script/UMG.CanvasPanel", ParentCanvas)
  end)
  if not Container or not slua.isValid(Container) then
    return false
  end
  local FVector2D = import("Vector2D") or _G.FVector2D
  for i = 1, _G.FovCircleOverlay.NumSegments do
    local border
    pcall(function()
      border = CGame:NewObjectFromPath("/Script/UMG.Border", Container)
    end)
    if border and slua.isValid(border) then
      pcall(function()
        border.RenderTransformPivot = FVector2D(0, 0.5)
        border:SetRenderTransformPivot(FVector2D(0, 0.5))
        border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end)
      do
        local slot = Container:AddChildToCanvas(border)
        if slot then
          pcall(function()
            slot:SetAlignment(FVector2D(0, 0.5))
          end)
        end
        _G.FovCircleOverlay.Lines[i] = {widget = border, slot = slot}
      end
    end
  end
  local MainSlot
  pcall(function()
    MainSlot = ParentCanvas:AddChildToCanvas(Container)
  end)
  if MainSlot then
    pcall(function()
      MainSlot:SetAutoSize(false)
      MainSlot:SetSize(FVector2D(0, 0))
      MainSlot:SetZOrder(995)
      MainSlot:SetAlignment(FVector2D(0, 0))
      MainSlot:SetPosition(FVector2D(0, 0))
    end)
  end
  _G.FovCircleOverlay.Container = Container
  _G.FovCircleOverlay.WidgetSlot = MainSlot
  _G.FovCircleOverlay.ParentCanvas = ParentCanvas
  return true
end

function _G.FovCircleOverlay.Update(pc, player)
  if not _G.FufuModConfig.EspFovCircle then
    if _G.FovCircleOverlay.Container and slua.isValid(_G.FovCircleOverlay.Container) then
      pcall(function()
        _G.FovCircleOverlay.Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
      end)
      _G.FovCircleOverlay.LastRadius = -1
    end
    return
  end
  local fovVal = 30
  local colIdx = 7
  local cData = _G.FufuModState.CustomTextData
  local WEAPON_TYPE = _G.__AimTouch_WeaponType or "NORMAL"
  local isADS = player.bIsGunADS or false
  if WEAPON_TYPE == "MORTAR" then
    fovVal = cData.AimTouchMortarFOV or 360
    colIdx = tonumber(cData.AimTouchMortarFOVColor) or 5
  elseif WEAPON_TYPE == "SHOTGUN" then
    fovVal = cData.AimTouchSGFOV or 40
    colIdx = tonumber(cData.AimTouchSGFOVColor) or 1
  elseif isADS then
    if WEAPON_TYPE == "SNIPER" then
      fovVal = cData.AimTouchSniperFOV or 20
      colIdx = tonumber(cData.AimTouchSniperFOVColor) or 4
    else
      fovVal = cData.AimTouchScopeFOV or 30
      colIdx = tonumber(cData.AimTouchScopeFOVColor) or 6
    end
  else
    fovVal = cData.AimTouchHipFOV or 30
    colIdx = tonumber(cData.AimTouchHipFOVColor) or 7
  end
  local rawCX = _G.__AimTouch_CenterX or 960
  local rawCY = _G.__AimTouch_CenterY or 540
  local vpX = _G.__AimTouch_ViewportX or 1920
  if not _G.FovCircleOverlay.Create() then
    return
  end
  local ParentCanvas = _G.FovCircleOverlay.ParentCanvas
  if not ParentCanvas or not slua.isValid(ParentCanvas) then
    return
  end
  local scaleX, scaleY, offsetX, offsetY = 1.0, 1.0, 0.0, 0.0
  pcall(function()
    local cg = ParentCanvas:GetCachedGeometry()
    if cg and SlateBlueprintLibrary then
      local FVector2D = import("Vector2D") or _G.FVector2D
      local pt0 = SlateBlueprintLibrary.AbsoluteToLocal(cg, FVector2D(0, 0))
      local pt1 = SlateBlueprintLibrary.AbsoluteToLocal(cg, FVector2D(100, 100))
      if pt0 and pt1 then
        scaleX = (pt1.X - pt0.X) / 100
        scaleY = (pt1.Y - pt0.Y) / 100
        offsetX = pt0.X
        offsetY = pt0.Y
      end
    end
  end)
  local centerX = rawCX * scaleX + offsetX
  local centerY = rawCY * scaleY + offsetY
  local avgScale = (scaleX + scaleY) / 2
  local rawRadius = fovVal / 100.0 * (vpX / 2.0)
  local targetRadius = rawRadius * avgScale
  if math.abs(_G.FovCircleOverlay.LastRadius - targetRadius) < 0.5 and _G.FovCircleOverlay.LastColor == colIdx and 0.5 > math.abs(_G.FovCircleOverlay.LastCX - centerX) and 0.5 > math.abs(_G.FovCircleOverlay.LastCY - centerY) then
    return
  end
  _G.FovCircleOverlay.LastRadius = targetRadius
  _G.FovCircleOverlay.LastColor = colIdx
  _G.FovCircleOverlay.LastCX = centerX
  _G.FovCircleOverlay.LastCY = centerY
  pcall(function()
    _G.FovCircleOverlay.Container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
  end)
  local FLinearColor = import("LinearColor") or _G.FLinearColor
  local r, g, b = GetFOVColor(colIdx)
  local dim = 0.55
  local color = FLinearColor and FLinearColor(r * dim, g * dim, b * dim, 1.0) or {
    R = r * dim * 255,
    G = g * dim * 255,
    B = b * dim * 255,
    A = 255
  }
  local numSegments = _G.FovCircleOverlay.NumSegments
  if not _G.FovCircleOverlay.PrecalcMath then
    _G.FovCircleOverlay.PrecalcMath = {}
    local angleStep = 360.0 / numSegments
    local math_cos = math.cos
    local math_sin = math.sin
    local math_rad = math.rad
    local math_atan2 = math.atan2 or math.atan
    for i = 1, numSegments do
      local angle1 = math_rad((i - 1) * angleStep)
      local angle2 = math_rad(i * angleStep)
      local c1, s1 = math_cos(angle1), math_sin(angle1)
      local c2, s2 = math_cos(angle2), math_sin(angle2)
      local dx_unit = c2 - c1
      local dy_unit = s2 - s1
      local dist_unit = math.sqrt(dx_unit * dx_unit + dy_unit * dy_unit)
      local angleDeg = math.deg(math_atan2(dy_unit, dx_unit))
      _G.FovCircleOverlay.PrecalcMath[i] = {
        c1 = c1,
        s1 = s1,
        dist_unit = dist_unit,
        angleDeg = angleDeg
      }
    end
  end
  pcall(function()
    local FVector2D = import("Vector2D") or _G.FVector2D
    for i = 1, numSegments do
      local mathData = _G.FovCircleOverlay.PrecalcMath[i]
      local x1 = targetRadius * mathData.c1
      local y1 = targetRadius * mathData.s1
      local dist = targetRadius * mathData.dist_unit
      local line = _G.FovCircleOverlay.Lines[i]
      if line and line.slot and slua.isValid(line.slot) then
        line.slot:SetPosition(FVector2D(centerX + x1, centerY + y1))
        line.slot:SetSize(FVector2D(dist + 0.8, _G.FovCircleOverlay.Thickness))
        line.widget:SetRenderAngle(mathData.angleDeg)
        line.widget:SetBrushColor(color)
      end
    end
  end)
end

function _G.CleanUpFovCircleOverlay()
  if _G.FovCircleOverlay and _G.FovCircleOverlay.Container and slua.isValid(_G.FovCircleOverlay.Container) then
    pcall(function()
      _G.FovCircleOverlay.Container:RemoveFromParent()
    end)
    pcall(function()
      _G.FovCircleOverlay.Container:ConditionalBeginDestroy()
    end)
  end
  _G.FovCircleOverlay.Container = nil
  _G.FovCircleOverlay.WidgetSlot = nil
  _G.FovCircleOverlay.ParentCanvas = nil
  _G.FovCircleOverlay.LastRadius = -1
end

function _G.AimTouch()
  pcall(function()
    if not _G.FufuModConfig.AimTouchEnable then
      return
    end
    local player = GameplayData.GetPlayerCharacter()
    if not slua.isValid(player) then
      return
    end
    local pc = player:GetPlayerControllerSafety()
    if not slua.isValid(pc) then
      return
    end
    local isFiring = player.bIsWeaponFiring
    local isADS = player.bIsGunADS
    local weapon = player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
    if not weapon and type(player.GetCurrentShootWeapon) == "function" then
      weapon = player:GetCurrentShootWeapon()
    end
    local isShotgun = false
    local isSniper = false
    local isMortar = false
    local currentAmmo = 1
    if slua.isValid(weapon) then
      local wID = type(weapon.GetWeaponID) == "function" and weapon:GetWeaponID() or 0
      local wName = type(weapon.GetWeaponName) == "function" and weapon:GetWeaponName() or ""
      if 1030000 <= wID and wID < 1040000 or wName:find("S686") or wName:find("S1897") or wName:find("S12") or wName:find("DBS") or wName:find("M1014") then
        isShotgun = true
      end
      if wName:find("Kar98") or wName:find("M24") or wName:find("AWM") or wName:find("Mosin") or wName:find("Win94") or wName:find("AMR") or wName:find("SKS") or wName:find("SLR") or wName:find("Mini") or wName:find("Mk14") or wName:find("QBU") or wName:find("Mk12") or wName:find("VSS") then
        isSniper = true
      end
      if wName:lower():find("mortar") or wName:lower():find("cối") then
        isMortar = true
      end
      if type(weapon.GetCurrentAmmo) == "function" then
        currentAmmo = weapon:GetCurrentAmmo()
      elseif weapon.ShootWeaponComponent and type(weapon.ShootWeaponComponent.GetCurrentAmmo) == "function" then
        currentAmmo = weapon.ShootWeaponComponent:GetCurrentAmmo()
      elseif weapon.CurrentAmmo ~= nil then
        currentAmmo = weapon.CurrentAmmo
      end
    end
    if _G.FufuModState.IsAutoFiring then
      pcall(function()
        player.bIsWeaponFiring = false
        if type(player.SetIsWeaponFiring) == "function" then
          player:SetIsWeaponFiring(false)
        end
        if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then
          pc:SetIsWeaponFiring(false)
        end
        local wepMgr = player.WeaponManagerComponent
        if slua.isValid(wepMgr) then
          wepMgr.bIsWeaponFiring = false
        end
      end)
      _G.FufuModState.IsAutoFiring = false
    end
    if isShotgun and currentAmmo <= 0 then
      return
    end
    local cond = 2
    local prioMode = 1
    local boneIdx = 1
    local speedVal = 50
    local fovVal = 30
    local maxDistMeters = 50
    local useVisCheck = false
    local igKnock = false
    local igBot = false
    local predVal = 0
    local recoilCompVal = 0
    if isMortar and _G.FufuModConfig.AimTouchMortar then
      local isPlaced = false
      pcall(function()
        if weapon and weapon.MortarState == 2 then
          isPlaced = true
        end
      end)
      if not isPlaced then
        return
      end
      cond = 2
      prioMode = 1
      boneIdx = 4
      speedVal = 100
      fovVal = _G.FufuModState.CustomTextData.AimTouchMortarFOV or 360
      maxDistMeters = 2000
      useVisCheck = false
      igKnock = false
      igBot = false
      predVal = _G.FufuModState.CustomTextData.AimTouchMortarPred or 0
    elseif isShotgun and _G.FufuModConfig.AimTouchSG then
      cond = _G.FufuModState.CustomTextData.AimTouchSGCond or 1
      if _G.FufuModConfig.AimTouchSGAutoFire then
        cond = 2
      end
      if cond == 1 and not isFiring then
        return
      end
      prioMode = _G.FufuModState.CustomTextData.AimTouchSGPrio or 1
      boneIdx = _G.FufuModState.CustomTextData.AimTouchSGBone or 2
      speedVal = _G.FufuModState.CustomTextData.AimTouchSGSpeed or 80
      fovVal = _G.FufuModState.CustomTextData.AimTouchSGFOV or 40
      maxDistMeters = _G.FufuModState.CustomTextData.AimTouchSGDist or 30
      useVisCheck = _G.FufuModConfig.AimTouchSGVisCheck
      igKnock = _G.FufuModConfig.AimTouchSGIgKnock
      igBot = _G.FufuModConfig.AimTouchSGIgBot
    elseif isADS then
      if isSniper and _G.FufuModConfig.AimTouchScopeSniper then
        cond = _G.FufuModState.CustomTextData.AimTouchSniperCond or 2
        if cond == 1 and not isFiring then
          return
        end
        prioMode = _G.FufuModState.CustomTextData.AimTouchSniperPrio or 1
        boneIdx = _G.FufuModState.CustomTextData.AimTouchSniperBone or 1
        speedVal = _G.FufuModState.CustomTextData.AimTouchSniperSpeed or 30
        fovVal = _G.FufuModState.CustomTextData.AimTouchSniperFOV or 20
        maxDistMeters = _G.FufuModState.CustomTextData.AimTouchSniperDist or 400
        useVisCheck = _G.FufuModConfig.AimTouchSniperVisCheck
        igKnock = _G.FufuModConfig.AimTouchSniperIgKnock
        igBot = _G.FufuModConfig.AimTouchSniperIgBot
        predVal = _G.FufuModState.CustomTextData.AimTouchSniperPred or 0
      elseif _G.FufuModConfig.AimTouchScopeAll then
        cond = _G.FufuModState.CustomTextData.AimTouchScopeCond or 1
        if cond == 1 and not isFiring then
          return
        end
        prioMode = _G.FufuModState.CustomTextData.AimTouchScopePrio or 1
        boneIdx = _G.FufuModState.CustomTextData.AimTouchScopeBone or 2
        speedVal = _G.FufuModState.CustomTextData.AimTouchScopeSpeed or 40
        fovVal = _G.FufuModState.CustomTextData.AimTouchScopeFOV or 20
        maxDistMeters = _G.FufuModState.CustomTextData.AimTouchScopeDist or 300
        useVisCheck = _G.FufuModConfig.AimTouchScopeVisCheck
        igKnock = _G.FufuModConfig.AimTouchScopeIgKnock
        igBot = _G.FufuModConfig.AimTouchScopeIgBot
        predVal = _G.FufuModState.CustomTextData.AimTouchScopePred or 0
        recoilCompVal = _G.FufuModState.CustomTextData.AimTouchScopeRecoil or 0
      else
        return
      end
    else
      if not _G.FufuModConfig.AimTouchHipfire then
        return
      end
      cond = _G.FufuModState.CustomTextData.AimTouchHipCond or 1
      if cond == 1 and not isFiring then
        return
      end
      prioMode = _G.FufuModState.CustomTextData.AimTouchHipPrio or 1
      boneIdx = _G.FufuModState.CustomTextData.AimTouchHipBone or 1
      speedVal = _G.FufuModState.CustomTextData.AimTouchHipSpeed or 50
      fovVal = _G.FufuModState.CustomTextData.AimTouchHipFOV or 30
      maxDistMeters = _G.FufuModState.CustomTextData.AimTouchHipDist or 250
      useVisCheck = _G.FufuModConfig.AimTouchHipVisCheck
      igKnock = _G.FufuModConfig.AimTouchHipIgKnock
      igBot = _G.FufuModConfig.AimTouchHipIgBot
    end
    local currentMaxDist = maxDistMeters * 100
    local enemies = _G.GetEnemyTargetsFromActors(currentMaxDist)
    if not enemies or #enemies == 0 then
      return
    end
    local FVector2D = import("Vector2D")
    local UGameplayStatics = import("GameplayStatics")
    local KismetMathLibrary = import("KismetMathLibrary")
    local camManager = UGameplayStatics.GetPlayerCameraManager(pc, 0)
    if not slua.isValid(camManager) then
      return
    end
    local camLoc = camManager:GetCameraLocation()
    if not camLoc then
      return
    end
    local ui_util = require("client.common.ui_util")
    if not ui_util then
      return
    end
    local viewportSize = ui_util.GetViewportSize()
    if not viewportSize then
      return
    end
    local centerX = viewportSize.X * 0.5
    local centerY = viewportSize.Y * 0.5
    local FOV_RADIUS = fovVal / 100.0 * (viewportSize.X / 2.0)
    local bestTarget
    local bestScore = 99999999
    local selBoneName = "head"
    if boneIdx == 1 then
      selBoneName = "head"
    elseif boneIdx == 2 then
      selBoneName = "spine_03"
    elseif boneIdx == 3 then
      selBoneName = "spine_01"
    elseif boneIdx == 4 then
      selBoneName = "pelvis"
    end
    for i, target in ipairs(enemies) do
      if slua.isValid(target) then
        pcall(function()
          if slua.isValid(target.Mesh) then
            target.Mesh.MeshComponentUpdateFlag = 0
          end
        end)
        if not igKnock or target.HealthStatus ~= 1 then
          if igBot then
            local tIsBot = false
            if target.bIsAI == true or target.IsAI == true then
              tIsBot = true
            end
            local pState = target.PlayerState
            if slua.isValid(pState) and (pState.bIsABot or pState.bIsBot) then
              tIsBot = true
            end
            if tIsBot then
              goto lbl_865
            end
          end
          if useVisCheck then
            local curTime = os.clock()
            local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
            _G.AimTouchVisCache = _G.AimTouchVisCache or {}
            if not _G.AimTouchVisCache[tId] or curTime - _G.AimTouchVisCache[tId].time > 0.2 then
              local isHidden = true
              pcall(function()
                if pc:LineOfSightTo(target) then
                  isHidden = false
                end
              end)
              _G.AimTouchVisCache[tId] = {hidden = isHidden, time = curTime}
            end
            if _G.AimTouchVisCache[tId].hidden then
              goto lbl_865
            end
          end
          local tPos = target:GetBonePos(selBoneName, {
            X = 0,
            Y = 0,
            Z = 0
          })
          if (not tPos or tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) and type(target.GetSocketLocation) == "function" then
            tPos = target:GetSocketLocation(selBoneName)
          end
          if (not tPos or tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) and type(target.K2_GetActorLocation) == "function" then
            tPos = target:K2_GetActorLocation()
            if tPos then
              if boneIdx == 1 then
                tPos.Z = tPos.Z + 70
              elseif boneIdx == 2 then
                tPos.Z = tPos.Z + 40
              elseif boneIdx == 3 then
                tPos.Z = tPos.Z + 20
              end
            end
          end
          if tPos and (tPos.X ~= 0 or tPos.Y ~= 0 or tPos.Z ~= 0) then
            local screen = FVector2D()
            local success = pc:ProjectWorldLocationToScreen(tPos, screen, false)
            if success and not (screen.X <= 0) and not (screen.Y <= 0) then
              local dx = screen.X - centerX
              local dy = screen.Y - centerY
              local distScreen = math.sqrt(dx * dx + dy * dy)
              if not (FOV_RADIUS < distScreen) then
                local currentScore = distScreen
                if prioMode == 2 then
                  currentScore = player:GetDistanceTo(target)
                elseif prioMode == 3 then
                  currentScore = target.Health or 100
                elseif prioMode == 4 then
                  local hp = target.Health or 100
                  local maxhp = target.HealthMax or 100
                  if maxhp <= 0 then
                    maxhp = 100
                  end
                  currentScore = hp / maxhp
                end
                if bestScore > currentScore then
                  bestScore = currentScore
                  bestTarget = target
                end
              end
            end
          end
        end
      end
      ::lbl_865::
    end
    if not slua.isValid(bestTarget) then
      return
    end
    local finalBonePos = bestTarget:GetBonePos(selBoneName, {
      X = 0,
      Y = 0,
      Z = 0
    })
    if (not finalBonePos or finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) and type(bestTarget.GetSocketLocation) == "function" then
      finalBonePos = bestTarget:GetSocketLocation(selBoneName)
    end
    if (not finalBonePos or finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) and type(bestTarget.K2_GetActorLocation) == "function" then
      finalBonePos = bestTarget:K2_GetActorLocation()
      if finalBonePos then
        if boneIdx == 1 then
          finalBonePos.Z = finalBonePos.Z + 70
        elseif boneIdx == 2 then
          finalBonePos.Z = finalBonePos.Z + 40
        elseif boneIdx == 3 then
          finalBonePos.Z = finalBonePos.Z + 20
        end
      end
    end
    if not finalBonePos or finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0 then
      return
    end
    if 0 < predVal then
      pcall(function()
        local tVelocity
        if type(bestTarget.GetVelocity) == "function" then
          tVelocity = bestTarget:GetVelocity()
        end
        if tVelocity and (tVelocity.X ~= 0 or tVelocity.Y ~= 0) then
          local distToEnemy = player:GetDistanceTo(bestTarget) / 100.0
          local ToF = distToEnemy / 800.0 * (predVal / 50.0)
          finalBonePos.X = finalBonePos.X + tVelocity.X * ToF
          finalBonePos.Y = finalBonePos.Y + tVelocity.Y * ToF
        end
      end)
    end
    local rot = KismetMathLibrary.FindLookAtRotation(camLoc, finalBonePos)
    if not rot then
      return
    end
    local currentRot = pc:GetControlRotation()
    if not currentRot then
      return
    end
    local deltaYaw = rot.Yaw - currentRot.Yaw
    local deltaPitch = rot.Pitch - currentRot.Pitch
    if isADS then
      local camRot
      if type(camManager.GetCameraRotation) == "function" then
        camRot = camManager:GetCameraRotation()
      end
      if camRot then
        deltaYaw = deltaYaw - (camRot.Yaw - currentRot.Yaw)
        deltaPitch = deltaPitch - (camRot.Pitch - currentRot.Pitch)
      end
    end
    if 180 < deltaYaw then
      deltaYaw = deltaYaw - 360
    end
    if deltaYaw < -180 then
      deltaYaw = deltaYaw + 360
    end
    if 180 < deltaPitch then
      deltaPitch = deltaPitch - 360
    end
    if deltaPitch < -180 then
      deltaPitch = deltaPitch + 360
    end
    local smoothFactor = 0.0
    if 100 <= speedVal then
      smoothFactor = 1.0
    else
      smoothFactor = speedVal / 100.0 * 0.3
      if smoothFactor < 0.01 then
        smoothFactor = 0.01
      end
    end
    local finalPitch = currentRot.Pitch + deltaPitch * smoothFactor
    local finalYaw = currentRot.Yaw + deltaYaw * smoothFactor
    if isMortar and _G.FufuModConfig.AimTouchMortar then
      local targetPos = {
        X = finalBonePos.X,
        Y = finalBonePos.Y,
        Z = finalBonePos.Z
      }
      local launchPos = camLoc
      pcall(function()
        if player.K2_GetActorLocation then
          local pLoc = player:K2_GetActorLocation()
          if pLoc then
            launchPos = {
              X = pLoc.X,
              Y = pLoc.Y,
              Z = pLoc.Z + 50
            }
          end
        end
      end)
      local CalcMortarTrajectory = function(V, G, tX, tY, tZ)
        local mDx = math.sqrt((tX - launchPos.X) ^ 2 + (tY - launchPos.Y) ^ 2) - 80
        if mDx < 500 then
          mDx = 500
        end
        local mDy = tZ - launchPos.Z
        local minVSq = G * (mDy + math.sqrt(mDx * mDx + mDy * mDy))
        if minVSq > V * V then
          V = math.sqrt(minVSq) + 100
        end
        local v2 = V * V
        local root = v2 * v2 - G * (G * mDx * mDx + 2 * mDy * v2)
        if 0 <= root then
          local angleRad = math.atan((v2 + math.sqrt(root)) / (G * mDx))
          local deg = math.deg(angleRad)
          if 35 <= deg and deg <= 89.5 then
            return true, deg, mDx / (V * math.cos(angleRad)), mDx
          end
        end
        return false, 45, 0, mDx
      end
      local vNear, gNear = 9070, 2744.0
      local vFar, gFar = 12520, 3920.0
      local vUltra, gUltra = 16800, 4410.0
      local isValid, physAngle, ToF, finalDx = false, 45, 0, 0
      local okNear, angNear, tofNear, dxN = CalcMortarTrajectory(vNear, gNear, targetPos.X, targetPos.Y, targetPos.Z)
      local okFar, angFar, tofFar, dxF = CalcMortarTrajectory(vFar, gFar, targetPos.X, targetPos.Y, targetPos.Z)
      local okUltra, angUltra, tofUltra, dxU = CalcMortarTrajectory(vUltra, gUltra, targetPos.X, targetPos.Y, targetPos.Z)
      if okNear and dxN <= 25000 then
        isValid, physAngle, ToF, finalDx = okNear, angNear, tofNear, dxN
      elseif okFar and dxF <= 40000 then
        isValid, physAngle, ToF, finalDx = okFar, angFar, tofFar, dxF
      elseif okUltra then
        isValid, physAngle, ToF, finalDx = okUltra, angUltra, tofUltra, dxU
      elseif okNear then
        isValid, physAngle, ToF, finalDx = okNear, angNear, tofNear, dxN
      end
      local targetCameraPitch = (physAngle - 45) / 43.0 * 90.0 - 60.0
      local deltaPitchMortar = targetCameraPitch - currentRot.Pitch
      if 180 < deltaPitchMortar then
        deltaPitchMortar = deltaPitchMortar - 360
      end
      if deltaPitchMortar < -180 then
        deltaPitchMortar = deltaPitchMortar + 360
      end
      finalPitch = currentRot.Pitch + deltaPitchMortar * smoothFactor
    end
    if 0 < recoilCompVal and isFiring then
      local pullDownForce = recoilCompVal / 50.0 * 1.5
      finalPitch = finalPitch - pullDownForce
    end
    local finalRot = {
      Pitch = finalPitch,
      Yaw = finalYaw,
      Roll = 0
    }
    pc:SetControlRotation(finalRot, "AimTouch")
    if isShotgun and _G.FufuModConfig.AimTouchSGAutoFire then
      pcall(function()
        local distToTarget = player:GetDistanceTo(bestTarget) / 100
        if distToTarget <= maxDistMeters then
          player.bIsWeaponFiring = true
          if type(player.SetIsWeaponFiring) == "function" then
            player:SetIsWeaponFiring(true)
          end
          if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then
            pc:SetIsWeaponFiring(true)
          end
          local wepMgr = player.WeaponManagerComponent
          if slua.isValid(wepMgr) then
            wepMgr.bIsWeaponFiring = true
          end
          local currentWep = player:GetCurrentWeapon()
          if slua.isValid(currentWep) and type(currentWep.StartFire) == "function" then
            currentWep:StartFire()
          end
          _G.FufuModState.IsAutoFiring = true
        end
      end)
    end
  end)
end

if _G.ColorConfig == nil then
  _G.ColorConfig = {
    VisibleColor = 4,
    InvisibleColor = 1,
    Brightness = 25,
    Glow = 3.0
  }
end
local COLOR_MAP = {
  [1] = {
    R = 255,
    G = 0,
    B = 0
  },
  [2] = {
    R = 255,
    G = 255,
    B = 255
  },
  [3] = {
    R = 255,
    G = 255,
    B = 0
  },
  [4] = {
    R = 0,
    G = 255,
    B = 0
  },
  [5] = {
    R = 0,
    G = 255,
    B = 255
  },
  [6] = {
    R = 0,
    G = 0,
    B = 255
  },
  [7] = {
    R = 255,
    G = 0,
    B = 255
  }
}
local GetAppliedColor = function(colorIdx, brightness)
  local base = COLOR_MAP[colorIdx] or COLOR_MAP[4]
  local b = brightness or _G.ColorConfig.Brightness or 25
  return {
    R = math.min(255, (base.R or 0) * b / 25),
    G = math.min(255, (base.G or 0) * b / 25),
    B = math.min(255, (base.B or 0) * b / 25),
    A = 255
  }
end
local GetConfigPaths = function(fileName)
  local paths = {}
  local android_packages = {
    "com.tencent.ig",
    "com.pubg.krmobile",
    "com.vng.pubgmobile",
    "com.rekoo.pubgm",
    "com.tencent.igfit",
    "com.pubg.tw",
    "com.tencent.pubgm"
  }
  for _, pkg in ipairs(android_packages) do
    table.insert(paths, "//storage/emulated/0/Android/data/" .. pkg .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
    table.insert(paths, "//storage/emulated/0/Android/data/" .. pkg .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName)
  end
  if os and os.getenv then
    local home = os.getenv("HOME")
    if home and home ~= "" then
      table.insert(paths, home .. "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
      table.insert(paths, home .. "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName)
    end
  end
  table.insert(paths, "Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
  table.insert(paths, "ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
  table.insert(paths, "../../ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
  return paths
end
local ConfigFileName = "FUFUMOD_settings.txt"
_G.LastConfigSaveStr = ""

function _G.SaveModSettings()
  pcall(function()
    local function serializeTable(tbl, indent)
      indent = indent or ""
      
      local items = {}
      for k, v in pairs(tbl) do
        local keyStr
        if type(k) == "string" then
          keyStr = string.format("[%q]", k)
        elseif type(k) == "number" then
          keyStr = "[" .. tostring(k) .. "]"
        else
          keyStr = "[" .. tostring(k) .. "]"
        end
        if type(v) == "table" then
          table.insert(items, indent .. keyStr .. " = " .. serializeTable(v, indent .. "  "))
        elseif type(v) == "string" then
          table.insert(items, indent .. keyStr .. " = " .. string.format("%q", v))
        elseif type(v) == "number" or type(v) == "boolean" then
          table.insert(items, indent .. keyStr .. " = " .. tostring(v))
        else
          table.insert(items, indent .. keyStr .. " = nil")
        end
      end
      return "{\n" .. table.concat(items, ",\n") .. "\n" .. indent:sub(1, #indent - 2) .. "}"
    end
    
    local data = [[
return {
FufuModConfig = ]] .. serializeTable(_G.FufuModConfig or {}, "  ") .. ",\n"
    data = data .. "CustomTextData = " .. serializeTable(_G.FufuModState.CustomTextData or {}, "  ") .. ",\n"
    data = data .. "ColorConfig = " .. serializeTable(_G.ColorConfig or {}, "  ") .. [[

}]]
    if data == _G.LastConfigSaveStr then
      return
    end
    _G.LastConfigSaveStr = data
    local paths = GetConfigPaths(ConfigFileName)
    for _, path in ipairs(paths) do
      local file = io.open(path, "w")
      if file then
        file:write(data)
        file:close()
        break
      end
    end
  end)
end

function _G.LoadModSettings()
  pcall(function()
    local paths = GetConfigPaths(ConfigFileName)
    local content
    for _, path in ipairs(paths) do
      local file = io.open(path, "r")
      if file then
        content = file:read("*a")
        file:close()
        break
      end
    end
    if content then
      local func = load(content)
      if func then
        local savedData = func()
        if savedData and type(savedData) == "table" then
          if savedData.FufuModConfig then
            for k, v in pairs(savedData.FufuModConfig) do
              _G.FufuModConfig[k] = v
            end
          end
          if savedData.CustomTextData then
            _G.FufuModState.CustomTextData = _G.FufuModState.CustomTextData or {}
            for k, v in pairs(savedData.CustomTextData) do
              _G.FufuModState.CustomTextData[k] = v
            end
          end
          if savedData.ColorConfig then
            for k, v in pairs(savedData.ColorConfig) do
              _G.ColorConfig[k] = v
            end
          end
        end
      end
    end
  end)
end

local function AutoSaveLoop()
  pcall(function()
    if _G.SaveModSettings then
      _G.SaveModSettings()
    end
  end)
  pcall(function()
    local okTicker, ticker = pcall(require, "common.time_ticker")
    if okTicker and ticker and ticker.AddTimerOnce then
      ticker.AddTimerOnce(3.0, AutoSaveLoop)
    end
  end)
end

if not _G.ModConfigLoaded then
  _G.LoadModSettings()
  AutoSaveLoop()
  _G.ModConfigLoaded = true
end

function _G.ReadLiveConfig()
  if _G.SaveModSettings then
    _G.SaveModSettings()
  end
end

_G.VIP_Attachments = {
  [1101004236] = {
    1010042307,
    1010042306,
    1010042308,
    1010042304,
    1010042300,
    1010042305,
    1010042299,
    1010042298,
    1010042297,
    1010042296,
    1010042295,
    1010042294,
    0,
    1010042314,
    1010042309,
    1010042316,
    1010042317,
    1010042318,
    1010042310,
    1010042315,
    1010042319,
    0
  },
  [1101001116] = {
    1010011106,
    1010011107,
    1010011108,
    0,
    1010011109,
    1010011112,
    1010011105,
    1010011104,
    1010011103,
    0,
    1010011102,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101001128] = {
    1010011232,
    1010011233,
    1010011234,
    1010011228,
    1010011227,
    1010011229,
    1010011226,
    1010011225,
    1010011224,
    1010011223,
    1010011222,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101001154] = {
    1010011487,
    1010011488,
    1010011489,
    1010011493,
    1010011490,
    1010011494,
    1010011486,
    1010011485,
    1010011484,
    1010011483,
    1010011482,
    1010011497,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010011498,
    0
  },
  [1101001174] = {
    1010011667,
    1010011668,
    1010011669,
    1010011673,
    1010011670,
    1010011674,
    1010011666,
    1010011665,
    1010011664,
    1010011663,
    1010011662,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101001213] = {
    1010012067,
    1010012068,
    1010012069,
    1010012072,
    1010012070,
    1010012073,
    1010012066,
    1010012065,
    1010012064,
    1010012063,
    1010012062,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012074,
    0
  },
  [1101001231] = {
    1010012267,
    1010012268,
    1010012269,
    1010012273,
    1010012272,
    1010012274,
    1010012266,
    1010012265,
    1010012264,
    1010012263,
    1010012262,
    1010012075,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012275,
    0
  },
  [1101001242] = {
    1010012357,
    1010012358,
    1010012359,
    1010012363,
    1010012362,
    1010012364,
    1010012356,
    1010012355,
    1010012354,
    1010012353,
    1010012352,
    1010012276,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012365,
    0
  },
  [1101001249] = {
    1010012437,
    1010012438,
    1010012439,
    1010012443,
    1010012442,
    1010012444,
    1010012436,
    1010012435,
    1010012434,
    1010012433,
    1010012432,
    1010012366,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012445,
    0
  },
  [1101001256] = {
    1010012588,
    1010012589,
    1010012590,
    1010012593,
    1010012592,
    1010012594,
    1010012587,
    1010012586,
    1010012585,
    1010012584,
    1010012583,
    1010012582,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012595,
    0
  },
  [1101001265] = {
    1010012698,
    1010012699,
    1010012700,
    1010012703,
    1010012702,
    1010012704,
    1010012697,
    1010012696,
    1010012695,
    1010012694,
    1010012693,
    1010012692,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012705,
    0
  },
  [1101001276] = {
    1010012698,
    1010012699,
    1010012700,
    1010012703,
    1010012702,
    1010012704,
    1010012697,
    1010012696,
    1010012695,
    1010012694,
    1010012693,
    1010012692,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010012705,
    0
  },
  [1101002029] = {
    1010020249,
    1010020250,
    1010020255,
    1010020247,
    1010020246,
    1010020248,
    1010020240,
    1010020239,
    1010020238,
    1010020237,
    1010020236,
    1010020235,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010020257,
    1010020256,
    1010020258
  },
  [1101002056] = {
    1010020519,
    0,
    0,
    1010020517,
    1010020516,
    1010020518,
    1010020500,
    1010020509,
    1010020508,
    1010020507,
    1010020506,
    1010020505,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101002081] = {
    1010020768,
    1010020769,
    1010020770,
    1010020766,
    1010020760,
    1010020767,
    1010020759,
    1010020758,
    1010020757,
    1010020756,
    1010020755,
    1010020776,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010020775,
    1010020777,
    1010020778
  },
  [1101003070] = {
    1010030654,
    1010030653,
    1010030655,
    1010030649,
    1010030648,
    1010030650,
    1010030647,
    1010030646,
    1010030645,
    1010030644,
    1010030643,
    1010030642,
    0,
    1010030658,
    1010030656,
    1010030660,
    1010030662,
    1010030659,
    1010030657,
    0,
    1010030663,
    0
  },
  [1101003080] = {
    1010030754,
    1010030753,
    1010030755,
    1010030749,
    1010030748,
    1010030750,
    1010030747,
    1010030746,
    1010030745,
    1010030744,
    1010030743,
    1010030742,
    0,
    1010030758,
    1010030756,
    1010030760,
    1010030762,
    1010030759,
    1010030757,
    0,
    1010030763,
    0
  },
  [1101003099] = {
    1010030943,
    1010030944,
    1010030945,
    1010030939,
    1010030938,
    1010030942,
    1010030937,
    1010030936,
    1010030935,
    1010030934,
    1010030933,
    1010030932,
    0,
    1010030947,
    1010030946,
    1010030948,
    1010030949,
    1010030953,
    1010030952,
    0,
    1010030955,
    0
  },
  [1101003119] = {
    1010031139,
    1010031140,
    1010031142,
    1010031138,
    1010031137,
    1010031146,
    1010031136,
    1010031135,
    1010031134,
    1010031133,
    1010031132,
    0,
    0,
    1010031144,
    1010031143,
    0,
    0,
    0,
    1010031145,
    0,
    0,
    0
  },
  [1101003146] = {
    1010031229,
    1010031230,
    1010031237,
    1010031228,
    1010031227,
    1010031242,
    1010031226,
    1010031225,
    1010031224,
    1010031223,
    1010031222,
    0,
    0,
    1010031239,
    1010031238,
    0,
    0,
    0,
    1010031240,
    0,
    0,
    0
  },
  [1101003167] = {
    1010031609,
    1010031610,
    1010031613,
    1010031608,
    1010031607,
    1010031617,
    1010031606,
    1010031605,
    1010031604,
    1010031603,
    1010031602,
    1010031618,
    0,
    1010031615,
    1010031614,
    1010031620,
    1010031622,
    1010031619,
    1010031616,
    0,
    1010031623,
    0
  },
  [1101003181] = {
    1010031765,
    1010031764,
    1010031766,
    1010031759,
    1010031758,
    1010031763,
    1010031757,
    1010031756,
    1010031755,
    1010031754,
    1010031753,
    1010031752,
    0,
    1010031769,
    1010031767,
    1010031773,
    1010031774,
    1010031772,
    1010031768,
    0,
    1010031775,
    0
  },
  [1101003195] = {
    1010031912,
    1010031911,
    1010031913,
    1010031908,
    1010031907,
    1010031909,
    1010031906,
    1010031905,
    1010031904,
    1010031903,
    1010031902,
    1010031901,
    0,
    1010031916,
    1010031914,
    1010031918,
    1010031919,
    1010031917,
    1010031915,
    0,
    1010031921,
    0
  },
  [1101003208] = {
    1010032034,
    1010032033,
    1010032045,
    1010032029,
    1010032028,
    1010032032,
    1010032027,
    1010032026,
    1010032025,
    1010032024,
    1010032023,
    1010032022,
    0,
    1010032038,
    1010032036,
    1010032042,
    1010032043,
    1010032039,
    1010032037,
    0,
    1010032044,
    0
  },
  [1101004046] = {
    1010040474,
    1010040475,
    1010040476,
    1010040472,
    1010040471,
    1010040473,
    1010040470,
    1010040469,
    1010040468,
    1010040467,
    1010040466,
    1010040481,
    0,
    1010040479,
    1010040477,
    1010040482,
    1010040483,
    1010040484,
    1010040478,
    1010040480,
    1010040485,
    0
  },
  [1101004062] = {
    1010040578,
    1010040577,
    1010040579,
    1010040575,
    1010040570,
    1010040576,
    1010040569,
    1010040568,
    1010040567,
    1010040566,
    1010040565,
    1010040564,
    0,
    1010040585,
    1010040580,
    1010040587,
    1010040588,
    1010040589,
    1010040584,
    1010040586,
    1010040590,
    1010040594
  },
  [1101004098] = {
    1010040924,
    1010040926,
    1010040925,
    0,
    1010040937,
    1010040938,
    1010040935,
    1010040934,
    1010040929,
    1010040928,
    1010040927,
    0,
    0,
    1010040939,
    1010040945,
    0,
    0,
    0,
    1010040944,
    1010040936,
    0,
    0
  },
  [1101004138] = {
    1010041136,
    1010041137,
    1010041138,
    1010041134,
    1010041129,
    1010041135,
    1010041128,
    1010041127,
    1010041126,
    1010041125,
    1010041124,
    0,
    0,
    1010041145,
    1010041139,
    0,
    0,
    0,
    1010041144,
    1010041146,
    0,
    0
  },
  [1101004163] = {
    1010041570,
    1010041574,
    1010041575,
    1010041568,
    1010041567,
    1010041569,
    1010041566,
    1010041565,
    1010041564,
    1010041560,
    1010041554,
    0,
    0,
    1010041578,
    1010041576,
    0,
    0,
    0,
    1010041577,
    1010041579,
    0,
    0
  },
  [1101004201] = {
    1010041956,
    1010041957,
    1010041958,
    1010041950,
    1010041949,
    1010041955,
    1010041948,
    1010041947,
    1010041946,
    1010041945,
    1010041944,
    1010041967,
    0,
    1010041965,
    1010041959,
    0,
    0,
    0,
    1010041960,
    1010041966,
    0,
    0
  },
  [1101004209] = {
    1010042038,
    1010042037,
    1010042039,
    1010042035,
    1010042034,
    1010042036,
    1010042029,
    1010042028,
    1010042027,
    1010042026,
    1010042025,
    1010042024,
    0,
    1010042046,
    1010042044,
    1010042048,
    1010042049,
    1010042054,
    1010042045,
    1010042047,
    1010042055,
    0
  },
  [1101004218] = {
    1010042128,
    1010042127,
    1010042129,
    1010042125,
    1010042124,
    1010042126,
    1010042119,
    1010042118,
    1010042117,
    1010042116,
    1010042115,
    1010042114,
    0,
    1010042136,
    1010042134,
    1010042138,
    1010042139,
    1010042144,
    1010042135,
    1010042137,
    1010042145,
    0
  },
  [1101004226] = {
    1010042238,
    1010042237,
    1010042239,
    1010042235,
    1010042234,
    1010042236,
    1010042233,
    1010042232,
    1010042231,
    1010042219,
    1010042218,
    1010042217,
    0,
    1010042243,
    1010042241,
    1010042245,
    1010042246,
    1010042247,
    1010042242,
    1010042244,
    1010042248,
    0
  },
  [1101004246] = {
    1010042406,
    1010042407,
    1010042408,
    1010042404,
    1010042400,
    1010042405,
    1010042399,
    1010042398,
    1010042397,
    1010042396,
    1010042395,
    1010042394,
    0,
    1010042414,
    1010042409,
    1010042416,
    1010042417,
    1010042418,
    1010042410,
    1010042415,
    1010042419,
    1010042420
  },
  [1101005038] = {
    0,
    0,
    1010050327,
    1010050329,
    1010050328,
    1010050330,
    1010050326,
    1010050325,
    1010050324,
    1010050323,
    1010050322,
    1010050334,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101005052] = {
    0,
    0,
    1010050467,
    1010050469,
    1010050468,
    1010050470,
    1010050466,
    1010050465,
    1010050464,
    1010050463,
    1010050462,
    1010050473,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101005098] = {
    0,
    0,
    1010050928,
    1010050930,
    1010050929,
    1010050932,
    1010050927,
    1010050926,
    1010050925,
    1010050924,
    1010050923,
    1010050922,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1101006062] = {
    1010060573,
    1010060572,
    1010060574,
    1010060564,
    1010060563,
    1010060571,
    1010060562,
    1010060561,
    1010060554,
    1010060553,
    1010060552,
    1010060551,
    0,
    1010060583,
    1010060581,
    1010060591,
    1010060592,
    1010060584,
    1010060582,
    0,
    1010060593,
    0
  },
  [1101006075] = {
    1010060702,
    1010060701,
    1010060703,
    1010060698,
    1010060697,
    1010060699,
    1010060696,
    1010060695,
    1010060694,
    1010060693,
    1010060692,
    1010060691,
    0,
    1010060706,
    1010060704,
    1010060708,
    1010060709,
    1010060707,
    1010060705,
    0,
    1010060711,
    0
  },
  [1101006085] = {
    1010060796,
    1010060795,
    1010060797,
    1010060793,
    1010060789,
    1010060794,
    1010060788,
    1010060787,
    1010060786,
    1010060785,
    1010060784,
    1010060783,
    0,
    1010060800,
    1010060798,
    1010060804,
    1010060805,
    1010060803,
    1010060799,
    0,
    1010060806,
    0
  },
  [1101007046] = {
    1010070410,
    1010070413,
    1010070414,
    1010070408,
    1010070407,
    1010070409,
    1010070406,
    1010070405,
    1010070404,
    1010070403,
    1010070402,
    1010070418,
    0,
    1010070417,
    1010070415,
    1010070420,
    1010070422,
    1010070419,
    1010070416,
    0,
    1010070423,
    0
  },
  [1101007062] = {
    1010070579,
    1010070578,
    1010070581,
    1010070576,
    1010070575,
    1010070577,
    1010070574,
    1010070573,
    1010070572,
    1010070571,
    1010070569,
    1010070568,
    0,
    1010070584,
    1010070582,
    1010070585,
    1010070586,
    1010070587,
    1010070583,
    0,
    1010070588,
    0
  },
  [1101007071] = {
    1010070663,
    1010070662,
    1010070664,
    1010070659,
    1010070658,
    1010070660,
    1010070657,
    1010070656,
    1010070655,
    1010070654,
    1010070653,
    1010070652,
    0,
    1010070667,
    1010070665,
    1010070668,
    1010070669,
    1010070670,
    1010070666,
    0,
    1010070672,
    0
  },
  [1101008051] = {
    1010080463,
    1010080464,
    1010080465,
    1010080459,
    1010080458,
    1010080462,
    1010080457,
    1010080456,
    1010080455,
    1010080454,
    1010080453,
    1010080452,
    0,
    1010080467,
    1010080466,
    1010080468,
    1010080469,
    1010080473,
    1010080472,
    0,
    1010080475,
    0
  },
  [1101008061] = {
    1010080563,
    1010080564,
    1010080565,
    1010080559,
    1010080558,
    1010080562,
    1010080557,
    1010080556,
    1010080555,
    1010080554,
    1010080553,
    0,
    0,
    1010080567,
    1010080566,
    0,
    0,
    0,
    1010080572,
    0,
    0,
    0
  },
  [1101008070] = {
    1010080609,
    1010080612,
    1010080613,
    1010080608,
    1010080607,
    1010080617,
    1010080606,
    1010080605,
    1010080604,
    1010080603,
    1010080602,
    0,
    0,
    1010080615,
    1010080614,
    0,
    0,
    0,
    1010080616,
    0,
    0,
    0
  },
  [1101008081] = {
    1010080740,
    1010080743,
    1010080745,
    1010080738,
    1010080737,
    1010080739,
    1010080736,
    1010080735,
    1010080734,
    1010080733,
    1010080732,
    1010080748,
    0,
    1010080747,
    1010080746,
    1010080750,
    1010080752,
    1010080749,
    1010080744,
    0,
    1010080753,
    0
  },
  [1101008104] = {
    1010080980,
    1010080982,
    1010080984,
    1010080978,
    1010080977,
    1010080979,
    1010080976,
    1010080975,
    1010080974,
    1010080973,
    1010080972,
    1010080992,
    0,
    1010080986,
    1010080985,
    1010080989,
    1010080987,
    1010080993,
    1010080983,
    0,
    1010080988,
    0
  },
  [1101008116] = {
    1010081110,
    1010081112,
    1010081114,
    1010081108,
    1010081107,
    1010081109,
    1010081106,
    1010081105,
    1010081104,
    1010081103,
    1010081102,
    0,
    0,
    1010081116,
    1010081115,
    0,
    0,
    0,
    1010081113,
    0,
    0,
    0
  },
  [1101008126] = {
    1010081210,
    1010081225,
    1010081226,
    1010081208,
    1010081207,
    1010081209,
    1010081206,
    1010081205,
    1010081204,
    1010081203,
    1010081202,
    1010081218,
    0,
    1010081217,
    1010081216,
    1010081219,
    1010081220,
    1010081222,
    1010081214,
    1010081228,
    1010081227,
    1010081229
  },
  [1101008136] = {
    1010081314,
    1010081315,
    1010081316,
    1010081312,
    1010081308,
    1010081313,
    1010081307,
    1010081306,
    1010081305,
    1010081304,
    1010081303,
    1010081302,
    0,
    1010081318,
    1010081317,
    1010081322,
    1010081323,
    1010081325,
    1010081324,
    0,
    1010081326,
    0
  },
  [1101008146] = {
    1010081401,
    1010081402,
    1010081403,
    1010081398,
    1010081397,
    1010081399,
    1010081396,
    1010081395,
    1010081394,
    1010081393,
    1010081392,
    1010081391,
    0,
    1010081405,
    1010081404,
    1010081406,
    1010081407,
    1010081409,
    1010081408,
    0,
    1010081411,
    0
  },
  [1101008154] = {
    1010081531,
    1010081532,
    1010081533,
    1010081528,
    1010081527,
    1010081529,
    1010081526,
    1010081525,
    1010081524,
    1010081523,
    1010081522,
    1010081521,
    0,
    1010081541,
    1010081534,
    1010081542,
    1010081543,
    1010081545,
    1010081544,
    0,
    1010081546,
    0
  },
  [1101008163] = {
    1010081582,
    1010081583,
    1010081584,
    1010081579,
    1010081578,
    1010081580,
    1010081577,
    1010081576,
    1010081575,
    1010081574,
    1010081573,
    1010081572,
    0,
    1010081586,
    1010081585,
    1010081587,
    1010081588,
    1010081590,
    1010081589,
    0,
    1010081592,
    0
  },
  [1101012033] = {
    1010120284,
    1010120285,
    1010120286,
    1010120280,
    1010120279,
    1010120283,
    1010120278,
    1010120277,
    1010120276,
    1010120275,
    1010120274,
    1010120273,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1010120287,
    0
  },
  [1101100012] = {
    1011000066,
    1011000067,
    1011000068,
    0,
    0,
    0,
    1011000058,
    1011000057,
    1011000056,
    1011000055,
    1011000054,
    1011000053,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1011000073,
    0
  },
  [1101102007] = {
    1011010025,
    1011010024,
    1011010026,
    1011010020,
    1011010019,
    1011010023,
    1011010018,
    1011010017,
    1011010016,
    1011010015,
    1011010014,
    1011010013,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1011010027,
    0
  },
  [1101102017] = {
    1011020027,
    1011020028,
    1011020029,
    1011020025,
    1011020024,
    1011020026,
    1011020019,
    1011020018,
    1011020017,
    1011020016,
    1011020015,
    1011020014,
    0,
    1011020036,
    1011020034,
    1011020038,
    1011020039,
    1011020044,
    1011020035,
    1011020037,
    1011020045,
    1011020047
  },
  [1101102025] = {
    1011020127,
    1011020128,
    1011020129,
    1011020125,
    1011020124,
    1011020126,
    1011020119,
    1011020118,
    1011020117,
    1011020116,
    1011020115,
    1011020114,
    0,
    1011020136,
    1011020134,
    1011020138,
    1011020139,
    1011020144,
    1011020135,
    1011020137,
    1011020145,
    0
  },
  [1101102041] = {
    1011020214,
    1011020215,
    1011020216,
    1011020212,
    1011020211,
    1011020213,
    1011020209,
    1011020208,
    1011020207,
    1011020206,
    1011020205,
    1011020204,
    0,
    1011020219,
    1011020217,
    1011020222,
    1011020223,
    1011020224,
    1011020218,
    1011020221,
    1011020225,
    1011020229
  },
  [1101102049] = {
    1011020356,
    1011020357,
    1011020358,
    1011020354,
    1011020350,
    1011020355,
    1011020349,
    1011020348,
    1011020347,
    1011020346,
    1011020345,
    1011020344,
    0,
    1011020364,
    1011020359,
    1011020366,
    1011020367,
    1011020368,
    1011020360,
    1011020365,
    1011020369,
    1011020370
  },
  [1101101007] = {
    1011020436,
    1011020437,
    1011020438,
    1011020434,
    1011020430,
    1011020435,
    1011020429,
    1011020428,
    1011020427,
    1011020426,
    1011020425,
    1011020424,
    0,
    1011020444,
    1011020439,
    1011020446,
    1011020447,
    1011020448,
    1011020440,
    1011020445,
    1011020449,
    1011020450
  },
  [1102001120] = {
    1020011137,
    1020011138,
    1020011139,
    1020011135,
    1020011134,
    1020011136,
    1020011133,
    1020011132,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1020011142,
    0,
    0
  },
  [1102001130] = {
    1020011247,
    1020011248,
    1020011249,
    1020011245,
    1020011244,
    1020011246,
    1020011243,
    1020011242,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1020011250,
    0,
    0
  },
  [1102002043] = {
    1020020372,
    1020020374,
    1020020373,
    1020020383,
    1020020380,
    1020020384,
    1020020379,
    1020020378,
    1020020377,
    1020020376,
    1020020375,
    1020020388,
    0,
    1020020385,
    1020020387,
    0,
    0,
    0,
    1020020386,
    0,
    0,
    0
  },
  [1102002061] = {
    1020020552,
    1020020554,
    1020020553,
    1020020563,
    1020020562,
    1020020564,
    1020020559,
    1020020558,
    1020020557,
    1020020556,
    1020020555,
    1020020578,
    0,
    1020020565,
    1020020567,
    1020020573,
    1020020574,
    1020020572,
    1020020566,
    0,
    1020020569,
    0
  },
  [1102002136] = {
    1020021314,
    1020021313,
    1020021315,
    1020021309,
    1020021308,
    1020021312,
    1020021307,
    1020021306,
    1020021305,
    1020021304,
    1020021303,
    1020021302,
    0,
    1020021318,
    1020021316,
    1020021323,
    1020021324,
    1020021322,
    1020021317,
    0,
    1020021325,
    0
  },
  [1102002424] = {
    1020024193,
    1020024192,
    1020024194,
    1020024189,
    1020024188,
    1020024190,
    1020024187,
    1020024186,
    1020024185,
    1020024184,
    1020024183,
    1020024182,
    0,
    1020024197,
    1020024195,
    1020024199,
    1020024200,
    1020024198,
    1020024196,
    0,
    1020024202,
    0
  },
  [1102003080] = {
    1020030755,
    1020030756,
    1020030758,
    0,
    1020030749,
    1020030754,
    1020030748,
    1020030747,
    1020030746,
    1020030745,
    1020030744,
    1020030764,
    0,
    1020030760,
    0,
    1020030759,
    1020030757,
    0,
    0,
    1020030765,
    0,
    0
  },
  [1102003100] = {
    1020030956,
    1020030957,
    1020030958,
    1020030954,
    1020030950,
    1020030955,
    1020030949,
    1020030948,
    1020030947,
    1020030946,
    1020030945,
    1020030944,
    0,
    1020030964,
    0,
    1020030960,
    1020030959,
    1020030965,
    0,
    1020030967,
    1020030966,
    1020030968
  },
  [1102005064] = {
    1020050588,
    1020050589,
    1020050590,
    0,
    0,
    0,
    1020050587,
    1020050586,
    1020050585,
    1020050584,
    1020050583,
    1020050582,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1020050592,
    0
  },
  [1103001101] = {
    1030010954,
    1030010955,
    1030010956,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1030010953,
    1030010952,
    1030010951,
    0,
    0,
    0,
    0,
    0,
    0,
    1030010957,
    0,
    1030010958
  },
  [1103001146] = {
    1030011344,
    1030011345,
    1030011346,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011343,
    1030011342,
    1030011341,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011347,
    0,
    1030011348
  },
  [1103001154] = {
    1030011484,
    1030011485,
    1030011486,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011483,
    1030011482,
    1030011481,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011487,
    0,
    1030011488
  },
  [1103001179] = {
    1030011738,
    1030011739,
    1030011741,
    0,
    0,
    0,
    1030011737,
    1030011736,
    1030011735,
    1030011734,
    1030011733,
    1030011732,
    1030011731,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011742,
    1030011743,
    1030011744
  },
  [1103001191] = {
    1030011858,
    1030011859,
    1030011861,
    0,
    0,
    0,
    1030011857,
    1030011856,
    1030011855,
    1030011854,
    1030011853,
    1030011852,
    1030011851,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011862,
    1030011863,
    1030011864
  },
  [1103001202] = {
    1030011948,
    1030011949,
    1030011950,
    0,
    0,
    0,
    1030011947,
    1030011946,
    1030011945,
    1030011944,
    1030011943,
    1030011942,
    1030011941,
    0,
    0,
    0,
    0,
    0,
    0,
    1030011951,
    1030011952,
    1030011953
  },
  [1103002030] = {
    1030020245,
    1030020246,
    1030020247,
    1030020252,
    1030020249,
    1030020253,
    1030020258,
    1030020257,
    1030020256,
    1030020255,
    1030020244,
    1030020243,
    1030020242,
    0,
    0,
    0,
    0,
    0,
    0,
    1030020248,
    0,
    0
  },
  [1103002059] = {
    1030020544,
    1030020545,
    1030020546,
    1030020542,
    1030020539,
    1030020543,
    1030020538,
    1030020537,
    1030020536,
    1030020535,
    1030020534,
    1030020533,
    1030020532,
    0,
    0,
    0,
    0,
    0,
    0,
    1030020547,
    1030020548,
    0
  },
  [1103002087] = {
    1030020824,
    1030020825,
    1030020826,
    0,
    0,
    0,
    1030020818,
    1030020817,
    1030020816,
    1030020815,
    1030020814,
    1030020813,
    1030020812,
    0,
    0,
    0,
    0,
    0,
    0,
    1030020827,
    1030020828,
    0
  },
  [1103002106] = {
    1030021009,
    1030021010,
    1030021012,
    1030021015,
    1030021014,
    1030021016,
    1030021008,
    1030021007,
    1030021006,
    1030021005,
    1030021004,
    1030021003,
    1030021002,
    0,
    0,
    0,
    0,
    0,
    0,
    1030021013,
    1030021017,
    0
  },
  [1103002113] = {
    1030021079,
    1030021080,
    1030021082,
    1030021085,
    1030021084,
    1030021086,
    1030021078,
    1030021077,
    1030021076,
    1030021075,
    1030021074,
    1030021073,
    1030021072,
    0,
    0,
    0,
    0,
    0,
    0,
    1030021083,
    1030021087,
    0
  },
  [1103003022] = {
    1030030165,
    1030030166,
    1030030167,
    1030030172,
    1030030169,
    1030030173,
    0,
    0,
    0,
    0,
    1030030164,
    1030030163,
    1030030162,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103003030] = {
    1030030256,
    1030030257,
    1030030258,
    1030030254,
    1030030253,
    1030030255,
    1030030248,
    1030030247,
    1030030246,
    1030030245,
    1030030244,
    1030030243,
    1030030242,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030259,
    1030030249,
    0
  },
  [1103003042] = {
    1030030374,
    1030030375,
    1030030376,
    1030030372,
    1030030369,
    1030030373,
    0,
    0,
    0,
    0,
    1030030364,
    1030030363,
    1030030362,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030377,
    0,
    0
  },
  [1103003051] = {
    1030030458,
    1030030459,
    1030030460,
    1030030456,
    1030030455,
    1030030457,
    0,
    0,
    0,
    0,
    1030030454,
    1030030453,
    1030030452,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030463,
    0,
    0
  },
  [1103003062] = {
    1030030568,
    1030030569,
    1030030570,
    1030030566,
    1030030565,
    1030030567,
    0,
    0,
    0,
    0,
    1030030564,
    1030030563,
    1030030562,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030572,
    0,
    0
  },
  [1103003079] = {
    1030030744,
    1030030745,
    1030030746,
    1030030742,
    1030030740,
    1030030743,
    1030030738,
    1030030737,
    1030030736,
    1030030735,
    1030030734,
    1030030733,
    1030030732,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030747,
    1030030739,
    0
  },
  [1103003087] = {
    1030030825,
    1030030826,
    1030030827,
    1030030823,
    1030030824,
    1030030824,
    1030030818,
    1030030817,
    1030030816,
    1030030815,
    1030030814,
    1030030813,
    1030030812,
    0,
    0,
    0,
    0,
    0,
    0,
    1030030828,
    1030030819,
    0
  },
  [1103004037] = {
    1030040315,
    1030040316,
    1030040317,
    1030040325,
    1030040324,
    1030040323,
    0,
    0,
    0,
    0,
    1030040314,
    1030040313,
    1030040312,
    1030040327,
    1030040326,
    0,
    0,
    0,
    1030040328,
    1030040329,
    0,
    0
  },
  [1103006030] = {
    1030060245,
    1030060246,
    1030060247,
    0,
    1030060253,
    1030060252,
    0,
    0,
    0,
    0,
    1030060244,
    1030060243,
    1030060242,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103007028] = {
    1030070233,
    1030070234,
    1030070235,
    1030070226,
    1030070225,
    1030070227,
    1030070218,
    1030070217,
    1030070216,
    1030070215,
    1030070214,
    1030070213,
    1030070212,
    0,
    0,
    0,
    0,
    0,
    0,
    1030070236,
    1030070219,
    0
  },
  [1103012010] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120038,
    1030120037,
    1030120036,
    1030120035,
    1030120034,
    1030120033,
    1030120032,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103012019] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120138,
    1030120137,
    1030120136,
    1030120135,
    1030120134,
    1030120133,
    1030120132,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103012031] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120258,
    1030120257,
    1030120256,
    1030120255,
    1030120254,
    1030120253,
    1030120252,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103012039] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1030120339,
    1030120338,
    1030120337,
    1030120336,
    1030120335,
    1030120334,
    1030120333,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  },
  [1103102007] = {
    1031020026,
    1031020027,
    1031020028,
    1031020024,
    1031020023,
    1031020025,
    1031020019,
    1031020018,
    1031020017,
    1031020016,
    1031020015,
    1031020014,
    1031020013,
    0,
    0,
    0,
    0,
    0,
    0,
    1031020029,
    0,
    0
  },
  [1105001034] = {
    0,
    0,
    0,
    0,
    1050010287,
    1050010289,
    1050010286,
    1050010285,
    1050010284,
    1050010283,
    1050010282,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050010292,
    0,
    0
  },
  [1105001048] = {
    0,
    0,
    0,
    1050010429,
    1050010428,
    1050010434,
    1050010427,
    1050010426,
    1050010425,
    1050010424,
    1050010423,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050010435,
    0,
    1050010436
  },
  [1105001069] = {
    0,
    0,
    0,
    1050010639,
    1050010638,
    1050010640,
    1050010637,
    1050010636,
    1050010635,
    1050010634,
    1050010633,
    1050010645,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050010643,
    1050010646,
    1050010644
  },
  [1105002091] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1050020847,
    1050020846,
    1050020845,
    1050020844,
    1050020843,
    1050020842,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1050020848
  },
  [1105010019] = {
    0,
    0,
    0,
    0,
    0,
    0,
    1050100144,
    1050100143,
    1050100142,
    1050100141,
    1050100139,
    1050100138,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
}
_G.BaseAttachToIndex = {
  [201010] = 1,
  [201005] = 1,
  [201004] = 1,
  [201009] = 2,
  [201003] = 2,
  [201002] = 2,
  [201011] = 3,
  [201007] = 3,
  [201006] = 3,
  [204012] = 4,
  [204005] = 4,
  [204008] = 4,
  [204011] = 5,
  [204004] = 5,
  [204007] = 5,
  [204013] = 6,
  [204006] = 6,
  [204009] = 6,
  [203001] = 7,
  [203002] = 8,
  [203003] = 9,
  [203014] = 10,
  [203004] = 11,
  [203015] = 12,
  [203005] = 13,
  [202002] = 14,
  [202001] = 15,
  [202004] = 16,
  [202005] = 17,
  [202007] = 18,
  [202006] = 19,
  [205002] = 20,
  [205003] = 20,
  [205001] = 20,
  [203018] = 21,
  [204014] = 22
}
_G.VipAttachToIndex = {}
for skinId, attachList in pairs(_G.VIP_Attachments) do
  for index, attachId in ipairs(attachList) do
    if attachId > 0 then
      _G.VipAttachToIndex[attachId] = index
    end
  end
end
_G.WeaponSkinMap = _G.WeaponSkinMap or {}
_G.VehicleSkinMap = _G.VehicleSkinMap or {}
_G.OutfitMap = _G.OutfitMap or {}
_G.skinIdCache = _G.skinIdCache or {}
_G.skinIdCache2 = _G.skinIdCache2 or {}
_G.OutfitSkins = {
  Suit = {
    1407994,
    1408021,
    1407906,
    1407453,
    1406388,
    1406387,
    1406386,
    1407142,
    1407550,
    1406638,
    1406872,
    1406971,
    1407103,
    1407512,
    1407391,
    1407285,
    1407330,
    1407329,
    1407286,
    1407285,
    1407277,
    1407276,
    1407275,
    1407225,
    1407224,
    1407259,
    1407161,
    1407160,
    1407107,
    1407106,
    1407079,
    1407048,
    1406977,
    1406976,
    1406898,
    1400569,
    1404000,
    1404049,
    1400119,
    1400117,
    1406060,
    1406891,
    1400687,
    1405160,
    1405145,
    1405436,
    1405435,
    1405434,
    1405064,
    1405207,
    1406398,
    1407812,
    1405132,
    1407856,
    1405121,
    1406889,
    1407278,
    1407279,
    1407381,
    1407380,
    1407916,
    1406469,
    1405870,
    1407140,
    1407141,
    1406385,
    1406140,
    1400782,
    1407392,
    1407318,
    1407317,
    1407404,
    1407402,
    1407401,
    1407387,
    1404434,
    1404437,
    1404440,
    1404448,
    1400324,
    1400708,
    1404043,
    1404048,
    1405953,
    1400101,
    1404153,
    1407440,
    1407441,
    1407522,
    1405069,
    1405355
  },
  Bag = {
    {
      501001,
      501002,
      501003
    },
    {
      1501001174,
      1501002174,
      1501003174
    },
    {
      1501001220,
      1501002220,
      1501003220
    },
    {
      1501001051,
      1501002051,
      1501003051
    },
    {
      1501001443,
      1501002443,
      1501003443
    },
    {
      1501001265,
      1501002265,
      1501003265
    },
    {
      1501001321,
      1501002321,
      1501003321
    },
    {
      1501001277,
      1501002277,
      1501003277
    },
    {
      1501001550,
      1501002550,
      1501003550
    },
    {
      1501001592,
      1501002592,
      1501003592
    },
    {
      1501001608,
      1501002608,
      1501003608
    },
    {
      1501001024,
      1501002024,
      1501003024
    },
    {
      1501001019,
      1501002019,
      1501003019
    },
    {
      1501001179,
      1501002179,
      1501003179
    },
    {
      1501001194,
      1501002194,
      1501003194
    },
    {
      1501001346,
      1501002346,
      1501003346
    },
    {
      1501001057,
      1501002057,
      1501003057
    },
    {
      1501001229,
      1501002229,
      1501003229
    },
    {
      1501001022,
      1501002022,
      1501003022
    },
    {
      1501001022,
      1501002022,
      1501003022
    }
  },
  Helmet = {
    {
      502001,
      502002,
      502003
    },
    {
      1502001014,
      1502002014,
      1502003014
    },
    {
      1502001349,
      1502002349,
      1502003349
    },
    {
      1502001012,
      1502002012,
      1502003012
    },
    {
      1502001009,
      1502002009,
      1502003009
    },
    {
      1502001397,
      1502002397,
      1502003397
    },
    {
      1502001390,
      1502002390,
      1502003390
    },
    {
      1502001381,
      1502002381,
      1502003381
    },
    {
      1502001358,
      1502002358,
      1502003358
    },
    {
      1502001350,
      1502002350,
      1502003350
    },
    {
      1502001342,
      1502002342,
      1502003342
    },
    {
      1502001058,
      1502002058,
      1502003058
    },
    {
      1502001031,
      1502002031,
      1502003031
    },
    {
      1502001054,
      1502002054,
      1502003054
    }
  },
  Pet = {
    50000,
    50001,
    50002,
    50003,
    50004,
    50005,
    50006,
    50021,
    50022,
    50038,
    50039,
    50040
  },
  Glider = {41511, 4151145},
  Parachute = {14011, 1401107},
  Gloves = {
    4520,
    452001,
    452002,
    452003
  }
}
_G.skinIdMappings = {
  [101004] = {
    101004,
    1101004246,
    1101004209,
    1101004226,
    1101004236,
    1101004062,
    1101004078,
    1101004086,
    1101004201,
    1101004218,
    1101004046
  },
  [101001] = {
    101001,
    1101001276,
    1101001265,
    1101001213,
    1101001172,
    1101001127,
    1101001230,
    1101001241
  },
  [101003] = {
    101003,
    1101003227,
    1103003208,
    1101003195,
    1101003187,
    1101003098,
    1101003166,
    1101003218
  },
  [101008] = {
    101008,
    1101008146,
    1101008154,
    1101008079,
    1101008126,
    1101008104,
    1101008146,
    1101008061,
    1101008116
  },
  [101006] = {
    101006,
    1101006106,
    1101006098,
    1101006085,
    1101006061,
    1101006074,
    1101006043,
    1101006032,
    1101006084
  },
  [101012] = {101012, 1101012033},
  [101007] = {
    101007,
    1101007062,
    1101007071
  },
  [102002] = {
    102002,
    1102002136,
    1102002043,
    1102002061,
    1102002424,
    1102002438
  },
  [101101] = {101101, 1101101007},
  [101102] = {101102, 1101102041},
  [102001] = {102001, 1102001120},
  [102003] = {102003, 1102003100},
  [101005] = {101005, 1101005098},
  [103001] = {
    103001,
    1103001202,
    1103001191
  },
  [103002] = {103002, 1103002106},
  [103003] = {
    103003,
    1103003042,
    1103003062,
    1103003099
  },
  [103012] = {
    103012,
    1103012039,
    1103012010
  },
  [104003] = {104003, 1104003037},
  [102005] = {102005, 1102005064},
  [104004] = {
    104004,
    1104004035,
    1104004041
  }
}
_G.VehicleSkins = {
  [1961001] = {
    1961007,
    1961149,
    1961069,
    1961013,
    1961014,
    1961015,
    1961016,
    1961017,
    1961018,
    1961020,
    1961021,
    1961024,
    1961025,
    1961029,
    1961030,
    1961031,
    1961032,
    1961033,
    1961034,
    1961035,
    1961036,
    1961037,
    1961038,
    1961039,
    1961040,
    1961041,
    1961042,
    1961043,
    1961044,
    1961045,
    1961046,
    1961047,
    1961048,
    1961049,
    1961050,
    1961051,
    1961052,
    1961053,
    1961054,
    1961055,
    1961056,
    1961057,
    1961058,
    1961059,
    1961060,
    1961061,
    1961062,
    1961063,
    1961064,
    1961065,
    1961066,
    1961067,
    1961068,
    1961136,
    1961137,
    1961138,
    1961139,
    1961140,
    1961141,
    1961142,
    1961143,
    1961144,
    1961145,
    1961147,
    1961148,
    1961010,
    1961150,
    1961151,
    1961152,
    1961153
  },
  [1903001] = {
    1903005,
    1903006,
    1903007,
    1903008,
    1903011,
    1903012,
    1903013,
    1903014,
    1903015,
    1903016,
    1903017,
    1903018,
    1903019,
    1903020,
    1903021,
    1903022,
    1903023,
    1903024,
    1903029,
    1903030,
    1903031,
    1903032,
    1903033,
    1903034,
    1903035,
    1903036,
    1903037,
    1903039,
    1903040,
    1903041,
    1903042,
    1903043,
    1903044,
    1903045,
    1903046,
    1903051,
    1903052,
    1903053,
    1903054,
    1903055,
    1903056,
    1903057,
    1903058,
    1903059,
    1903060,
    1903061,
    1903062,
    1903063,
    1903066,
    1903067,
    1903068,
    1903069,
    1903070,
    1903071,
    1903072,
    1903073,
    1903074,
    1903075,
    1903076,
    1903079,
    1903080,
    1903081,
    1903082,
    1903084,
    1903085,
    1903086,
    1903087,
    1903088,
    1903089,
    1903090,
    1903189,
    1903190,
    1903191,
    1903192,
    1903193,
    1903194,
    1903195,
    1903196,
    1903197,
    1903198,
    1903199,
    1903200,
    1903201,
    1903202,
    1903203,
    1903204,
    1903205,
    1903206,
    1903207,
    1903208,
    1903209,
    1903210,
    1903211,
    1903212,
    1903213,
    1903214,
    1903215,
    1903216,
    1903217,
    1903218,
    1903219,
    1903220,
    1903221,
    1903222,
    1903223,
    1903225,
    1903226,
    1903227,
    1903228
  },
  [1915001] = {
    1915002,
    1915003,
    1915007,
    1915005,
    1915006,
    1915008,
    1915009,
    1915010,
    1915011,
    1915012,
    1915013,
    1915014,
    1915015,
    1915016,
    1915017,
    1915018,
    1915019,
    1915020,
    1915021,
    1915022,
    1915023,
    1915024,
    1915025,
    1915026,
    1915027,
    1915099
  },
  [1908001] = {
    1908002,
    1908003,
    1908094,
    1908006,
    1908007,
    1908008,
    1908009,
    1908010,
    1908011,
    1908012,
    1908013,
    1908015,
    1908016,
    1908017,
    1908018,
    1908019,
    1908021,
    1908023,
    1908030,
    1908031,
    1908032,
    1908033,
    1908034,
    1908035,
    1908036,
    1908037,
    1908039,
    1908040,
    1908041,
    1908043,
    1908047,
    1908049,
    1908050,
    1908051,
    1908052,
    1908053,
    1908054,
    1908055,
    1908056,
    1908057,
    1908059,
    1908060,
    1908061,
    1908062,
    1908063,
    1908064,
    1908066,
    1908067,
    1908068,
    1908069,
    1908070,
    1908075,
    1908076,
    1908077,
    1908078,
    1908080,
    1908081,
    1908082,
    1908083,
    1908084,
    1908085,
    1908086,
    1908087,
    1908088,
    1908089,
    1908091,
    1908095,
    1908096,
    1908097,
    1908098,
    1908099,
    1908100,
    1908101,
    1908102,
    1908104,
    1908105,
    1908106,
    1908107,
    1908108,
    1908109,
    1908110,
    1908111,
    1908112,
    1908188,
    1908189
  },
  [1907001] = {
    1907007,
    1907008,
    1907010,
    1907011,
    1907012,
    1907013,
    1907014,
    1907016,
    1907018,
    1907019,
    1907021,
    1907022,
    1907023,
    1907025,
    1907026,
    1907027,
    1907028,
    1907029,
    1907030,
    1907032,
    1907033,
    1907034,
    1907035,
    1907036,
    1907037,
    1907038,
    1907040,
    1907041,
    1907043,
    1907044,
    1907045,
    1907046,
    1907047,
    1907048,
    1907049,
    1907050,
    1907051,
    1907052,
    1907053,
    1907054,
    1907055,
    1907056,
    1907058,
    1907059,
    1907060,
    1907061,
    1907062,
    1907063,
    1907064,
    1907065,
    1907066,
    1907067,
    1907068,
    1907069,
    1907070,
    1907071,
    1907072,
    1907073,
    1907074
  }
}
_G.CustSlotType = {
  ClothesEquipemtSlot = 5,
  BackpackEquipemtSlot = 8,
  HelmetEquipemtSlot = 9,
  ParachuteEquipemtSlot = 11,
  GlideEquipemtSlot = 15
}
local DownloadGameItem = function(id)
  local puffer_manager = require("client.slua.logic.download.puffer.puffer_manager")
  local puffer_const = require("client.slua.logic.download.puffer_const")
  if puffer_manager and puffer_const and puffer_manager.GetState(puffer_const.ENUM_DownloadType.ODPTD, {id}) ~= puffer_const.ENUM_DownloadState.Done then
    puffer_manager.Download(puffer_const.ENUM_DownloadType.ODPTD, {id})
  end
end
_G.download_item = DownloadGameItem

function _G.get_skin_id(weaponID)
  if not weaponID then
    return nil
  end
  local targetSkinId = _G.WeaponSkinMap and _G.WeaponSkinMap[weaponID]
  if targetSkinId and 0 < targetSkinId then
    if not _G.skinIdCache2[targetSkinId] then
      if _G.download_item then
        pcall(_G.download_item, targetSkinId)
      end
      _G.skinIdCache2[targetSkinId] = true
    end
    return targetSkinId
  end
  return weaponID
end

function _G.equip_character_avatar(Character)
  if not (Character and slua.isValid(Character)) or not Character.AvatarComponent2 then
    return
  end
  local BackpackUtils = import("BackpackUtils")
  local SlotSyncData = Character.AvatarComponent2.NetAvatarData and Character.AvatarComponent2.NetAvatarData.SlotSyncData
  if not (SlotSyncData and slua.isValid(SlotSyncData)) or not BackpackUtils then
    return
  end
  local EquipAvatar = function(ApplyDataIdx, mappedSkin, ApplyEquipSlot, isLevelDependent, levelFunc)
    if not mappedSkin or mappedSkin == 0 then
      return
    end
    local slotData = SlotSyncData:Get(ApplyDataIdx)
    if slotData and slotData.SlotID == ApplyEquipSlot then
      local applyItemId = mappedSkin
      if isLevelDependent and type(mappedSkin) == "table" then
        local level = levelFunc(slotData.AdditionalItemID) or 1
        if level < 1 then
          level = 1
        end
        if 3 < level then
          level = 3
        end
        applyItemId = mappedSkin[level] or mappedSkin[1]
      end
      if not applyItemId or applyItemId == 0 or slotData.ItemId == applyItemId then
        return
      end
      if not _G.skinIdCache[applyItemId] then
        if _G.download_item then
          pcall(_G.download_item, applyItemId)
        end
        _G.skinIdCache[applyItemId] = true
      end
      slotData.ItemId = applyItemId
      SlotSyncData:Set(ApplyDataIdx, slotData)
      Character.AvatarComponent2:OnRep_BodySlotStateChanged()
    end
  end
  local hasGliderSlot = false
  local hasParachuteSlot = false
  for i = 0, SlotSyncData:Num() - 1 do
    local slotData = SlotSyncData:Get(i)
    if slotData then
      if slotData.SlotID == _G.CustSlotType.GlideEquipemtSlot then
        hasGliderSlot = true
      end
      if slotData.SlotID == _G.CustSlotType.ParachuteEquipemtSlot then
        hasParachuteSlot = true
      end
    end
  end
  if not hasGliderSlot then
    SlotSyncData:Add({
      SlotID = _G.CustSlotType.GlideEquipemtSlot,
      ItemId = 0
    })
  end
  if not hasParachuteSlot then
    SlotSyncData:Add({
      SlotID = _G.CustSlotType.ParachuteEquipemtSlot,
      ItemId = 0
    })
  end
  for i = 0, SlotSyncData:Num() - 1 do
    EquipAvatar(i, _G.OutfitMap.Suit or 0, _G.CustSlotType.ClothesEquipemtSlot, false)
    EquipAvatar(i, _G.OutfitMap.Bag, _G.CustSlotType.BackpackEquipemtSlot, true, BackpackUtils.GetEquipmentBagLevel)
    EquipAvatar(i, _G.OutfitMap.Helmet, _G.CustSlotType.HelmetEquipemtSlot, true, BackpackUtils.GetEquipmentHelmetLevel)
    EquipAvatar(i, _G.OutfitMap.Parachute or 0, _G.CustSlotType.ParachuteEquipemtSlot, false)
    EquipAvatar(i, _G.OutfitMap.Glider or 0, _G.CustSlotType.GlideEquipemtSlot, false)
    EquipAvatar(i, _G.OutfitMap.Gloves or 0, 6, false)
  end
end

function _G.ApplyWeaponSkins(PlayerCharacter)
  pcall(function()
    local WeaponManager = PlayerCharacter:GetWeaponManager()
    if not slua.isValid(WeaponManager) then
      return
    end
    for slot = 1, 3 do
      local Weapon = WeaponManager:GetInventoryWeaponByPropSlot(slot)
      if slua.isValid(Weapon) and slua.isValid(Weapon.synData) then
        do
          local WeaponID = Weapon:GetWeaponID()
          local SkinID = _G.get_skin_id(WeaponID) or WeaponID
          local isModified = false
          local SkinData = Weapon.synData:Get(7)
          if SkinData and SkinData.defineID and SkinData.defineID.TypeSpecificID ~= SkinID then
            SkinData.defineID.TypeSpecificID = SkinID
            Weapon.synData:Set(7, SkinData)
            if Weapon.SetWeaponAvatarID then
              pcall(function()
                Weapon:SetWeaponAvatarID(SkinID)
              end)
            end
            if not _G.skinIdCache[SkinID] then
              _G.download_item(SkinID)
              _G.skinIdCache[SkinID] = true
            end
            isModified = true
          end
          if 10000000 <= SkinID and _G.VIP_Attachments and _G.VIP_Attachments[SkinID] then
            for AttachIdx = 0, 5 do
              local attachData = Weapon.synData:Get(AttachIdx)
              if attachData then
                local defineIDRef = slua.IndexReference(attachData, "defineID")
                if defineIDRef then
                  local attachmentId = defineIDRef.TypeSpecificID
                  if attachmentId and 0 < attachmentId then
                    local mapIndex = _G.BaseAttachToIndex[attachmentId] or _G.VipAttachToIndex[attachmentId]
                    if mapIndex and _G.VIP_Attachments[SkinID][mapIndex] and _G.VIP_Attachments[SkinID][mapIndex] > 0 then
                      local targetAttachId = _G.VIP_Attachments[SkinID][mapIndex]
                      if targetAttachId ~= attachmentId then
                        attachData.defineID.TypeSpecificID = targetAttachId
                        Weapon.synData:Set(AttachIdx, attachData)
                        if not _G.skinIdCache2[targetAttachId] then
                          if _G.download_item then
                            pcall(_G.download_item, targetAttachId)
                          end
                          _G.skinIdCache2[targetAttachId] = true
                        end
                        isModified = true
                      end
                    end
                  end
                end
              end
            end
          end
          if isModified then
            if Weapon.DelayHandleAvatarMeshChanged then
              pcall(function()
                Weapon:DelayHandleAvatarMeshChanged()
              end)
            end
            if Weapon.OnRep_synData then
              pcall(function()
                Weapon:OnRep_synData()
              end)
            end
          end
        end
      end
    end
  end)
end

function _G.ApplyVehicleSkins(PlayerCharacter)
  pcall(function()
    local Vehicle = PlayerCharacter:GetCurrentVehicle()
    if not slua.isValid(Vehicle) then
      _G.LastVehicleEntity = nil
      return
    end
    if _G.LastVehicleEntity == Vehicle and _G.CurrentEquipVehicleID ~= nil then
      return
    end
    local VehicleAvatar = Vehicle.VehicleAvatar or Vehicle.VehicleAvatarComponent_BP or Vehicle:GetAvatarComponent()
    if not slua.isValid(VehicleAvatar) then
      return
    end
    local defId = tostring(VehicleAvatar:GetDefaultAvatarID() or Vehicle.VehicleID or "")
    local currentId = tostring(Vehicle:GetAvatarId() or "")
    local applySkinId = 0
    for baseMapId, targetSkin in pairs(_G.VehicleSkinMap) do
      if defId:find(tostring(baseMapId)) or currentId:find(tostring(baseMapId)) then
        applySkinId = targetSkin
        break
      end
    end
    if applySkinId and 0 < applySkinId then
      _G.skinIdCache = _G.skinIdCache or {}
      if not _G.skinIdCache[applySkinId] then
        if _G.download_item then
          pcall(_G.download_item, applySkinId)
        end
        _G.skinIdCache[applySkinId] = true
      end
      VehicleAvatar.curSwitchEffectId = 7303001
      if VehicleAvatar.ChangeItemAvatar then
        VehicleAvatar:ChangeItemAvatar(applySkinId, true)
      end
      _G.CurrentEquipVehicleID = applySkinId
      _G.LastVehicleEntity = Vehicle
    end
  end)
end

function _G.HandlePetLogic()
  pcall(function()
    local petSkin = _G.OutfitMap.Pet
    if not petSkin or petSkin == 0 or petSkin == 50000 or petSkin == _G.LastAppliedPet then
      return
    end
    _G.skinIdCache = _G.skinIdCache or {}
    if not _G.skinIdCache[petSkin] then
      if _G.download_item then
        pcall(_G.download_item, petSkin)
      end
      _G.skinIdCache[petSkin] = true
    end
    local ModuleManager = require("client.module_framework.ModuleManager")
    if ModuleManager then
      local logic_pet = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.logic_pet)
      if logic_pet then
        if logic_pet.SetCurPetID then
          logic_pet:SetCurPetID(petSkin)
        end
        if logic_pet.EquipPet then
          logic_pet:EquipPet(petSkin)
        end
      end
    end
    _G.LastAppliedPet = petSkin
  end)
end

function _G.ForceRefreshSkinMaps()
  pcall(function()
    if not _G.FufuModState or not _G.FufuModState.CustomTextData then
      return
    end
    local cData = _G.FufuModState.CustomTextData
    if _G.OutfitSkins then
      if cData.SkinSuit and _G.OutfitSkins.Suit[cData.SkinSuit] then
        _G.OutfitMap.Suit = _G.OutfitSkins.Suit[cData.SkinSuit]
      end
      if cData.SkinBag and _G.OutfitSkins.Bag[cData.SkinBag] then
        _G.OutfitMap.Bag = _G.OutfitSkins.Bag[cData.SkinBag]
      end
      if cData.SkinHelmet and _G.OutfitSkins.Helmet[cData.SkinHelmet] then
        _G.OutfitMap.Helmet = _G.OutfitSkins.Helmet[cData.SkinHelmet]
      end
      if cData.SkinGloves and _G.OutfitSkins.Gloves and _G.OutfitSkins.Gloves[cData.SkinGloves] then
        _G.OutfitMap.Gloves = _G.OutfitSkins.Gloves[cData.SkinGloves]
      end
    end
    if _G.skinIdMappings then
      if cData.SkinM416 and _G.skinIdMappings[101004] and _G.skinIdMappings[101004][cData.SkinM416] then
        _G.WeaponSkinMap[101004] = _G.skinIdMappings[101004][cData.SkinM416]
      end
      if cData.SkinAKM and _G.skinIdMappings[101001] and _G.skinIdMappings[101001][cData.SkinAKM] then
        _G.WeaponSkinMap[101001] = _G.skinIdMappings[101001][cData.SkinAKM]
      end
      if cData.SkinSCAR and _G.skinIdMappings[101003] and _G.skinIdMappings[101003][cData.SkinSCAR] then
        _G.WeaponSkinMap[101003] = _G.skinIdMappings[101003][cData.SkinSCAR]
      end
      if cData.SkinM762 and _G.skinIdMappings[101008] and _G.skinIdMappings[101008][cData.SkinM762] then
        _G.WeaponSkinMap[101008] = _G.skinIdMappings[101008][cData.SkinM762]
      end
      if cData.SkinAUG and _G.skinIdMappings[101006] and _G.skinIdMappings[101006][cData.SkinAUG] then
        _G.WeaponSkinMap[101006] = _G.skinIdMappings[101006][cData.SkinAUG]
      end
      if cData.SkinHoney and _G.skinIdMappings[101012] and _G.skinIdMappings[101012][cData.SkinHoney] then
        _G.WeaponSkinMap[101012] = _G.skinIdMappings[101012][cData.SkinHoney]
      end
      if cData.SkinQBZ and _G.skinIdMappings[101007] and _G.skinIdMappings[101007][cData.SkinQBZ] then
        _G.WeaponSkinMap[101007] = _G.skinIdMappings[101007][cData.SkinQBZ]
      end
      if cData.SkinASM and _G.skinIdMappings[101101] and _G.skinIdMappings[101101][cData.SkinASM] then
        _G.WeaponSkinMap[101101] = _G.skinIdMappings[101101][cData.SkinASM]
      end
      if cData.SkinACE32 and _G.skinIdMappings[101102] and _G.skinIdMappings[101102][cData.SkinACE32] then
        _G.WeaponSkinMap[101102] = _G.skinIdMappings[101102][cData.SkinACE32]
      end
      if cData.SkinUMP and _G.skinIdMappings[102002] and _G.skinIdMappings[102002][cData.SkinUMP] then
        _G.WeaponSkinMap[102002] = _G.skinIdMappings[102002][cData.SkinUMP]
      end
      if cData.SkinUZI and _G.skinIdMappings[102001] and _G.skinIdMappings[102001][cData.SkinUZI] then
        _G.WeaponSkinMap[102001] = _G.skinIdMappings[102001][cData.SkinUZI]
      end
      if cData.SkinVector and _G.skinIdMappings[102003] and _G.skinIdMappings[102003][cData.SkinVector] then
        _G.WeaponSkinMap[102003] = _G.skinIdMappings[102003][cData.SkinVector]
      end
      if cData.SkinBIZON and _G.skinIdMappings[102005] and _G.skinIdMappings[102005][cData.SkinBIZON] then
        _G.WeaponSkinMap[102005] = _G.skinIdMappings[102005][cData.SkinBIZON]
      end
      if cData.SkinGroza and _G.skinIdMappings[101005] and _G.skinIdMappings[101005][cData.SkinGroza] then
        _G.WeaponSkinMap[101005] = _G.skinIdMappings[101005][cData.SkinGroza]
      end
      if cData.SkinKar98K and _G.skinIdMappings[103001] and _G.skinIdMappings[103001][cData.SkinKar98K] then
        _G.WeaponSkinMap[103001] = _G.skinIdMappings[103001][cData.SkinKar98K]
      end
      if cData.SkinM24 and _G.skinIdMappings[103002] and _G.skinIdMappings[103002][cData.SkinM24] then
        _G.WeaponSkinMap[103002] = _G.skinIdMappings[103002][cData.SkinM24]
      end
      if cData.SkinAWM and _G.skinIdMappings[103003] and _G.skinIdMappings[103003][cData.SkinAWM] then
        _G.WeaponSkinMap[103003] = _G.skinIdMappings[103003][cData.SkinAWM]
      end
      if cData.SkinAMR and _G.skinIdMappings[103012] and _G.skinIdMappings[103012][cData.SkinAMR] then
        _G.WeaponSkinMap[103012] = _G.skinIdMappings[103012][cData.SkinAMR]
      end
      if cData.SkinS12K and _G.skinIdMappings[104003] and _G.skinIdMappings[104003][cData.SkinS12K] then
        _G.WeaponSkinMap[104003] = _G.skinIdMappings[104003][cData.SkinS12K]
      end
      if cData.SkinDBS and _G.skinIdMappings[104004] and _G.skinIdMappings[104004][cData.SkinDBS] then
        _G.WeaponSkinMap[104004] = _G.skinIdMappings[104004][cData.SkinDBS]
      end
    end
    if _G.VehicleSkins then
      if cData.SkinDacia and _G.VehicleSkins[1903001] and _G.VehicleSkins[1903001][cData.SkinDacia] then
        _G.VehicleSkinMap[1903001] = _G.VehicleSkins[1903001][cData.SkinDacia]
      end
      if cData.SkinUAZ and _G.VehicleSkins[1908001] and _G.VehicleSkins[1908001][cData.SkinUAZ] then
        _G.VehicleSkinMap[1908001] = _G.VehicleSkins[1908001][cData.SkinUAZ]
      end
      if cData.SkinCoupe and _G.VehicleSkins[1961001] and _G.VehicleSkins[1961001][cData.SkinCoupe] then
        _G.VehicleSkinMap[1961001] = _G.VehicleSkins[1961001][cData.SkinCoupe]
      end
      if cData.SkinBuggy and _G.VehicleSkins[1907001] and _G.VehicleSkins[1907001][cData.SkinBuggy] then
        _G.VehicleSkinMap[1907001] = _G.VehicleSkins[1907001][cData.SkinBuggy]
      end
      if cData.SkinMirado and _G.VehicleSkins[1915001] and _G.VehicleSkins[1915001][cData.SkinMirado] then
        _G.VehicleSkinMap[1915001] = _G.VehicleSkins[1915001][cData.SkinMirado]
      end
      if cData.SkinParachute and _G.ParachuteSkins and _G.ParachuteSkins[14011] and _G.ParachuteSkins[14011][cData.SkinParachute] then
        _G.OutfitMap.Parachute = _G.ParachuteSkins[14011][cData.SkinParachute]
      end
      if cData.SkinGlider and _G.GliderSkins and _G.GliderSkins[41511] and _G.GliderSkins[41511][cData.SkinGlider] then
        _G.OutfitMap.Glider = _G.GliderSkins[41511][cData.SkinGlider]
      end
    end
  end)
end

function _G.InitializeSkinModSystem()
  pcall(function()
    local LobbyAvatar = package.loaded["client.logic.avatar.LobbyAvatar"] or require("client.logic.avatar.LobbyAvatar")
    if LobbyAvatar and not _G.LobbyBypassHacked then
      local originalPutonEquipment = LobbyAvatar.PutonEquipment
      
      function LobbyAvatar:PutonEquipment(itemID, tAvatarCustom, tExtraData)
        local attachIndex = _G.BaseAttachToIndex and _G.BaseAttachToIndex[itemID]
        if attachIndex then
          local holdingWeaponSkinID = self.GetCurHoldingWeaponSkinID and self:GetCurHoldingWeaponSkinID()
          if holdingWeaponSkinID and 10000000 <= holdingWeaponSkinID and _G.VIP_Attachments and _G.VIP_Attachments[holdingWeaponSkinID] then
            local vipAttachID = _G.VIP_Attachments[holdingWeaponSkinID][attachIndex]
            if vipAttachID and 0 < vipAttachID then
              if self.HandleDownload then
                self:HandleDownload(vipAttachID, nil, nil, false)
              end
              itemID = vipAttachID
            end
          end
        end
        if originalPutonEquipment then
          return originalPutonEquipment(self, itemID, tAvatarCustom, tExtraData)
        end
      end
      
      local originalCharEquipWeaponByResId = LobbyAvatar.CharEquipWeaponByResId
      
      function LobbyAvatar:CharEquipWeaponByResId(resID, isUse, isAsync, SocketName)
        local retValue = originalCharEquipWeaponByResId and originalCharEquipWeaponByResId(self, resID, isUse, isAsync, SocketName) or nil
        if isUse and self.GetEquipments then
          local equipments = self:GetEquipments()
          for _, equip in ipairs(equipments) do
            if _G.BaseAttachToIndex and _G.BaseAttachToIndex[equip.itemID] then
              self:PutonEquipment(equip.itemID, equip.CustomInfo, {bIsUse = false})
            end
          end
        end
        return retValue
      end
      
      _G.LobbyBypassHacked = true
    end
  end)
  pcall(function()
    local Common_Items_UIBP = package.loaded["client.slua.component.item.ItemChildren.Common_Items_UIBP"] or require("client.slua.component.item.ItemChildren.Common_Items_UIBP")
    if Common_Items_UIBP and not _G.IconBaloHacked then
      local originalInitView = Common_Items_UIBP.InitView
      
      function Common_Items_UIBP:InitView(nItemId, nCount, nValidTime, tExtraData)
        tExtraData = tExtraData or {}
        local displayResId
        if _G.get_skin_id then
          local skinID = _G.get_skin_id(nItemId)
          if skinID and skinID ~= nItemId then
            displayResId = skinID
          end
        end
        local attachIndex = _G.BaseAttachToIndex and _G.BaseAttachToIndex[nItemId]
        if not displayResId and attachIndex then
          local GameplayData = require("GameLua.GameCore.Data.GameplayData")
          local LocalPlayer = GameplayData and GameplayData.GetPlayerCharacter()
          if slua.isValid(LocalPlayer) then
            local currentWeapon = LocalPlayer:GetCurrentWeapon()
            if slua.isValid(currentWeapon) then
              local weaponID = currentWeapon:GetWeaponID()
              local finalSkinID = _G.get_skin_id(weaponID) or weaponID
              if 10000000 <= finalSkinID and _G.VIP_Attachments and _G.VIP_Attachments[finalSkinID] then
                local vipAttachID = _G.VIP_Attachments[finalSkinID][attachIndex]
                if vipAttachID and 0 < vipAttachID then
                  displayResId = vipAttachID
                end
              end
            end
          end
        end
        if displayResId then
          tExtraData.displayResId = displayResId
          if not _G.skinIdCache2[displayResId] then
            if _G.download_item then
              pcall(_G.download_item, displayResId)
            end
            _G.skinIdCache2[displayResId] = true
          end
        end
        if originalInitView then
          return originalInitView(self, nItemId, nCount, nValidTime, tExtraData)
        end
      end
      
      _G.IconBaloHacked = true
    end
  end)
end

_G.TDFTDeKillCounts = _G.TDFTDeKillCounts or {}
local CACHED_LinearColor = import("LinearColor")
local CACHED_GoldColor = CACHED_LinearColor and CACHED_LinearColor(1.0, 0.8, 0.0, 1.0) or nil
local CACHED_UI_Manager
_G.NeedCheckDeadBoxTimer = 0
_G.LastCheckDeadBoxTime = 0

function _G.ForceEnableKillCounterUI()
  pcall(function()
    local KillCounterUISubsystem = package.loaded["GameLua.Mod.BaseMod.Client.KillCounter.KillCounterUISubsystem"] or require("GameLua.Mod.BaseMod.Client.KillCounter.KillCounterUISubsystem")
    if KillCounterUISubsystem and KillCounterUISubsystem.__inner_impl and not _G.KCUISystemHacked2 then
      local kcImpl = KillCounterUISubsystem.__inner_impl
      
      function kcImpl.CheckSupportKCUI()
        return true
      end
      
      function kcImpl:CheckNeedMainKillCounterUI(PlayerWeapon, PlayerID)
        if slua.isValid(PlayerWeapon) then
          local WeaponID = PlayerWeapon:GetWeaponID()
          self:UpdateMainKillCounterUI(true, WeaponID, _G.get_skin_id(WeaponID) or WeaponID)
        else
          self:UpdateMainKillCounterUI(false)
        end
      end
      
      local originalUpdateMainKillCounterUI = kcImpl.UpdateMainKillCounterUI
      
      function kcImpl:UpdateMainKillCounterUI(bShow, WeaponID, AvatarID)
        AvatarID = bShow and _G.get_skin_id(WeaponID) or AvatarID
        if originalUpdateMainKillCounterUI then
          originalUpdateMainKillCounterUI(self, bShow, WeaponID, AvatarID)
        end
      end
      
      _G.KCUISystemHacked2 = true
    end
    local ModuleManager = require("client.module_framework.ModuleManager")
    if ModuleManager and not _G.KCLogicHacked2 then
      local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
      if LogicKillCounter then
        function LogicKillCounter.CheckSupportKC()
          return true
        end
        
        function LogicKillCounter.CheckSupportKillCounterAvatar()
          return true
        end
        
        function LogicKillCounter.CheckHasWeaponKillCounter()
          return true
        end
        
        function LogicKillCounter.GetBaseKillCounterIdByWeaponId()
          return 2100004
        end
        
        function LogicKillCounter.GetEquipedKillCounterId()
          return 2100004
        end
        
        function LogicKillCounter.GetMyEquipedKillCounterId()
          return 2100004
        end
        
        function LogicKillCounter:GetOneWeaponKillCountInBattle(uid, weaponId)
          return _G.TDFTDeKillCounts[weaponId] or 0
        end
        
        function LogicKillCounter:GetWeaponKillCountByUid(uid, weaponId)
          return _G.TDFTDeKillCounts[weaponId] or 0
        end
        
        _G.KCLogicHacked2 = true
      end
    end
    local killInfoPath = "GameLua.Mod.BaseMod.Client.KillInfoTips.KillInfo"
    local KillInfo = package.loaded[killInfoPath] or require(killInfoPath)
    if KillInfo and KillInfo.__inner_impl and not _G.KillInfoCounterHacked then
      local originalFileItem = KillInfo.__inner_impl.FileItem
      
      function KillInfo.__inner_impl:FileItem(DamageRecordData)
        pcall(function()
          local LocalPlayer = require("GameLua.GameCore.Data.GameplayData").GetPlayerCharacter()
          if slua.isValid(LocalPlayer) and DamageRecordData.Causer == LocalPlayer:GetPlayerNameSafety() then
            local currentWeapon = LocalPlayer:GetCurrentWeapon()
            if slua.isValid(currentWeapon) then
              local weaponID = currentWeapon:GetWeaponID()
              local skinID = _G.get_skin_id(weaponID)
              if skinID then
                DamageRecordData.CauserWeaponAvatarID = skinID
              end
              if _G.OutfitMap.Suit and _G.OutfitMap.Suit ~= 0 then
                DamageRecordData.CauserClothAvatarID = _G.OutfitMap.Suit
              end
              if CACHED_GoldColor then
                DamageRecordData.IsUseColor, DamageRecordData.UseColor = true, CACHED_GoldColor
              end
              if DamageRecordData.ResultHealthStatus == 2 then
                _G.TDFTDeKillCounts[weaponID] = (_G.TDFTDeKillCounts[weaponID] or 0) + 1
                _G.NeedCheckDeadBoxTimer = 50
                if not CACHED_UI_Manager then
                  CACHED_UI_Manager = require("client.slua_ui_framework.manager")
                end
                local uiMainKillCounter = CACHED_UI_Manager.GetUI(CACHED_UI_Manager.UI_Config_InGame.MainKillCounter)
                if uiMainKillCounter and uiMainKillCounter.UpdateWeaponID then
                  local mainAvatarID = skinID or currentWeapon:GetWeaponMainAvatarID()
                  uiMainKillCounter:UpdateWeaponID(weaponID, mainAvatarID)
                  local kcModule = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
                  local kcItemID = kcModule:GetEquipedKillCounterId(0, mainAvatarID)
                  uiMainKillCounter:SetKillCounterItemShowWithNum(kcItemID, _G.TDFTDeKillCounts[weaponID], mainAvatarID)
                end
              end
            end
          end
        end)
        if originalFileItem then
          return originalFileItem(self, DamageRecordData)
        end
      end
      
      _G.KillInfoCounterHacked = true
    end
    local SwitchWeaponSlotMode2 = package.loaded["GameLua.Mod.BaseMod.Client.MainControlUI.SwitchWeaponSlotMode2"] or require("GameLua.Mod.BaseMod.Client.MainControlUI.SwitchWeaponSlotMode2")
    if SwitchWeaponSlotMode2 and SwitchWeaponSlotMode2.__inner_impl and not _G.SlotBaseHacked then
      function SwitchWeaponSlotMode2.__inner_impl:CheckShowKCIcon()
        if slua.isValid(self.KillCounterImg) then
          self.KillCounterImg:SetVisibility(import("ESlateVisibility").SelfHitTestInvisible)
        end
      end
      
      _G.SlotBaseHacked = true
    end
  end)
end

local cached_GameplayStatics, cached_PlayerTombBox, cached_ActorClass

function _G.DeadBox_TemperRequest(PlayerController)
  if _G.NeedCheckDeadBoxTimer <= 0 then
    return
  end
  local curTime = os.clock()
  if _G.LastCheckDeadBoxTime and curTime - _G.LastCheckDeadBoxTime < 2.0 then
    return
  end
  _G.LastCheckDeadBoxTime = curTime
  _G.NeedCheckDeadBoxTimer = _G.NeedCheckDeadBoxTimer - 1
  local PlayerCharacter = PlayerController:GetPlayerCharacterSafety()
  if not slua.isValid(PlayerCharacter) then
    return
  end
  if not cached_GameplayStatics then
    cached_GameplayStatics = import("GameplayStatics")
    cached_ActorClass = import("Actor")
    cached_PlayerTombBox = import("PlayerTombBox")
  end
  if not _G.CachedActorArray then
    _G.CachedActorArray = slua.Array(UEnums.EPropertyClass.Object, cached_ActorClass)
  end
  local UI_Util = require("client.common.ui_util")
  local GameInstance = UI_Util and UI_Util.GetGameInstance()
  if not GameInstance or not cached_GameplayStatics then
    return
  end
  local deadBoxes = cached_GameplayStatics.GetAllActorsOfClass(GameInstance, cached_PlayerTombBox, _G.CachedActorArray)
  for _, deadBoxActor in pairs(deadBoxes) do
    if slua.isValid(deadBoxActor) and not deadBoxActor.bIsTDSkinApplied then
      local damageCauser = deadBoxActor.DamageCauser
      if damageCauser and damageCauser.PlayerKey == PlayerController.PlayerKey then
        local DeadBoxAvatarComponent = deadBoxActor.DeadBoxAvatarComponent_BP
        if slua.isValid(DeadBoxAvatarComponent) then
          do
            local currentBoxSkinId = 0
            if PlayerCharacter.CurrentVehicle and _G.CurrentEquipVehicleID and _G.CurrentEquipVehicleID ~= 0 then
              currentBoxSkinId = tonumber(tostring(_G.CurrentEquipVehicleID) .. "1") or 0
            else
              local currentWeapon = PlayerCharacter:GetCurrentWeapon()
              if slua.isValid(currentWeapon) and currentWeapon.synData then
                local weaponSkinData = currentWeapon.synData:Get(7)
                if weaponSkinData and weaponSkinData.defineID then
                  currentBoxSkinId = weaponSkinData.defineID.TypeSpecificID
                end
              end
            end
            if currentBoxSkinId ~= 0 then
              pcall(function()
                DeadBoxAvatarComponent:ResetItemAvatar()
                DeadBoxAvatarComponent:PreChangeItemAvatar(currentBoxSkinId)
                DeadBoxAvatarComponent:SyncChangeItemAvatar(currentBoxSkinId)
              end)
            end
            deadBoxActor.bIsTDSkinApplied = true
          end
        end
      end
    end
  end
end

function _G.InitModMenuTab()
  if _G.ModMenuInitialized then
    return
  end
  _G.ModMenuInitialized = true
  _G.FufuModState.CustomTextData = _G.FufuModState.CustomTextData or {
    OuterSpeed = 10,
    InnerSpeed = 10,
    OuterRecoil = 0,
    HRecoil = 0.3,
    VRecoil = 0.3,
    IpadViewFOV = 120,
    IpadViewVehicleFOV = 120,
    IpadViewScopeFOV = 60,
    SkinSuit = 1,
    SkinBag = 1,
    SkinHelmet = 1,
    SkinM416 = 1,
    SkinAKM = 1,
    SkinSCAR = 1,
    SkinM762 = 1,
    SkinAUG = 1,
    SkinHoney = 1,
    SkinQBZ = 1,
    SkinASM = 1,
    SkinACE32 = 1,
    SkinUMP = 1,
    SkinUZI = 1,
    SkinVector = 1,
    SkinGroza = 1,
    SkinKar98K = 1,
    SkinM24 = 1,
    SkinAWM = 1,
    SkinAMR = 1,
    SkinS12K = 1,
    SkinDacia = 1,
    SkinUAZ = 1,
    SkinCoupe = 1,
    SkinBuggy = 1,
    SkinMirado = 1,
    SkinBIZON = 1,
    SkinGlider = 1,
    SkinParachute = 1,
    SkinGloves = 1
  }
  EnsureAimbotForceTextDefaults()
  local LocUtil = _G.LocUtil
  if not LocUtil and package.loaded["client.common.LocUtil"] then
    LocUtil = require("client.common.LocUtil")
  end
  if LocUtil and not LocUtil._IsModMenuHooked then
    local old_get = LocUtil.GetLocalizeResStr
    
    function LocUtil.GetLocalizeResStr(id)
      if type(id) == "string" and not tonumber(id) then
        return id
      end
      return old_get(id)
    end
    
    LocUtil._IsModMenuHooked = true
  end
  local SettingPageDefine = require("client.logic.NewSetting.SettingPageDefine")
  local SettingCatalog = require("client.logic.NewSetting.SettingCatalog")
  if not SettingPageDefine.ModMenu then
    local AliasMap = require("client.slua.umg.NewSetting.Item.AliasMap")
    local MakeColorSwitcher = function(key, text, configKey, expandHandle, defaultVal)
      return {
        Key = key,
        UI = AliasMap.Switcher,
        Text = "      " .. text,
        ExpandHandle = expandHandle,
        SwitcherText = {
          "Red",
          "White",
          "Yellow",
          "Green",
          "Cyan",
          "Blue",
          "Purple"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4,
          5,
          6,
          7
        },
        GetFunc = function()
          return _G.FufuModConfig[configKey] or defaultVal or 4
        end,
        SetFunc = function(c, v)
          local val = math.floor(v + 0.5)
          if val < 1 then
            val = 1
          end
          if 7 < val then
            val = 7
          end
          _G.FufuModConfig[configKey] = val
          return true
        end
      }
    end
    local StackAimbot = {
      {
        Key = "ModMenu_Aimbot_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Aimbot Jarak Jauh Kustom",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.CustomAimbot
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.CustomAimbot = v
          return true
        end
      },
      {
        Key = "ModMenu_Aimbot_Speed",
        UI = AliasMap.Slider,
        Text = "   Kecepatan Aimbot Jarak Jauh",
        ExpandHandle = "ModMenu_Aimbot_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.OuterSpeed or 10
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.OuterSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_Aimbot_Recoil",
        UI = AliasMap.Slider,
        Text = "   Kompensasi Recoil",
        ExpandHandle = "ModMenu_Aimbot_Ex",
        MinValue = 0,
        MaxValue = 50,
        min = 0,
        max = 50,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.OuterRecoil or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.OuterRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_AimbotClose_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Aimbot Jarak Dekat Kustom",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.CustomAimbotClose
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.CustomAimbotClose = v
          return true
        end
      },
      {
        Key = "ModMenu_AimbotClose_Speed",
        UI = AliasMap.Slider,
        Text = "   Kecepatan Aimbot Jarak Dekat",
        ExpandHandle = "ModMenu_AimbotClose_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.InnerSpeed or 10
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.InnerSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_HRecoil_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Kurangi Recoil Horizontal (Drop senjata ambil ulang)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.CustomHRecoil
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.CustomHRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_HRecoil_Val",
        UI = AliasMap.Slider,
        Text = "   Nilai Recoil Horizontal",
        ExpandHandle = "ModMenu_HRecoil_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return math.floor(((_G.FufuModState.CustomTextData.HRecoil or 0.3) - 0.3) / 4.7 * 100 + 0.5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.HRecoil = 0.3 + v / 100.0 * 4.7
          return true
        end
      },
      {
        Key = "ModMenu_VRecoil_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Kurangi Recoil Vertikal (Drop senjata ambil ulang)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.CustomVRecoil
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.CustomVRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_VRecoil_Val",
        UI = AliasMap.Slider,
        Text = "   Nilai Recoil Vertikal",
        ExpandHandle = "ModMenu_VRecoil_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return math.floor(((_G.FufuModState.CustomTextData.VRecoil or 0.3) - 0.3) / 4.7 * 100 + 0.5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.VRecoil = 0.3 + v / 100.0 * 4.7
          return true
        end
      },
      {
        Key = "ModMenu_LessShake",
        UI = AliasMap.Switcher,
        Text = "#Kurangi Guncangan Scope",
        GetFunc = function()
          return _G.FufuModConfig.LessShake
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LessShake = v
          return true
        end
      },
      {
        Key = "ModMenu_Accuracy",
        UI = AliasMap.Switcher,
        Text = "#Peluru Lurus",
        GetFunc = function()
          return _G.FufuModConfig.Accuracy
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.Accuracy = v
          return true
        end
      },
      {
        Key = "ModMenu_Crosshair",
        UI = AliasMap.Switcher,
        Text = "#Crosshair Senjata Kecil",
        GetFunc = function()
          return _G.FufuModConfig.Crosshair
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.Crosshair = v
          return true
        end
      },
      {
        Key = "ModMenu_AutoHead",
        UI = AliasMap.Switcher,
        Text = "#Aimbot Kepala",
        GetFunc = function()
          return _G.FufuModConfig.AutoHead
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AutoHead = v
          return true
        end
      }
    }
    local StackAimbotForce = {
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#SETTING AIMBOT (NO AIM ASIST)",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_AT_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Enable Royal & Custom Aimbot (Aktifkan Aimbot Royal & Custom)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.AimTouchEnable
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchEnable = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "   ▶ Hipfire Aimbot (Aimbot No Scope)",
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.AimTouchHipfire
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchHipfire = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_IgKnock",
        UI = AliasMap.Switcher,
        Text = "      Ignore Knocked Enemies (Abaikan Musuh Knock)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchHipIgKnock
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchHipIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_IgBot",
        UI = AliasMap.Switcher,
        Text = "      Ignore Bots (Abaikan Bot)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchHipIgBot
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchHipIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Vis",
        UI = AliasMap.Switcher,
        Text = "      Visibility Check (Periksa Dinding)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchHipVisCheck
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchHipVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Prio",
        UI = AliasMap.Switcher,
        Text = "      Priority (Prioritas - 1:Center 2:Distance 3:HP 4:HP%)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        SwitcherText = {
          "Center",
          "Distance",
          "HP",
          "HP%"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchHipPrio or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipPrio = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Bone",
        UI = AliasMap.Switcher,
        Text = "      Bone Target (Target Tulang - 1:Head 2:Chest 3:Stomach 4:Pelvis)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        SwitcherText = {
          "Head",
          "Chest",
          "Stomach",
          "Pelvis"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchHipBone or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipBone = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Cond",
        UI = AliasMap.Switcher,
        Text = "      Condition (Kondisi - 1:Aim when firing 2:Always aim)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        SwitcherText = {
          "Aim when firing",
          "Always aim"
        },
        SwitcherValue = {1, 2},
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchHipCond or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipCond = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Spd",
        UI = AliasMap.Slider,
        Text = "      Smoothing / Speed (Kehalusan / Kecepatan - 1-100)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchHipSpeed or 50
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_FOV",
        UI = AliasMap.Slider,
        Text = "      FOV Range (Rentang FOV - 1-100)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchHipFOV or 30
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_FOVColor",
        UI = AliasMap.Slider,
        Text = "      FOV Circle Color (Warna Lingkaran FOV)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 7,
        min = 1,
        max = 7,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchHipFOVColor or 7
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipFOVColor = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Hip_Dist",
        UI = AliasMap.Slider,
        Text = "      Distance (Jarak - 1-500m)",
        ExpandHandle = "ModMenu_AT_Hip_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return math.floor((_G.FufuModState.CustomTextData.AimTouchHipDist or 250) / 5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchHipDist = v * 5
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "   ▶ Shotgun Aimbot (Hanya untuk Shotgun)",
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSG
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSG = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_AutoFire",
        UI = AliasMap.Switcher,
        Text = "      Auto Fire (Tembak Otomatis - may cause damage bug if not firing manually)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSGAutoFire
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSGAutoFire = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_IgKnock",
        UI = AliasMap.Switcher,
        Text = "      Ignore Knocked Enemies (Abaikan Musuh Knock)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSGIgKnock
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSGIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_IgBot",
        UI = AliasMap.Switcher,
        Text = "      Ignore Bots (Abaikan Bot)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSGIgBot
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSGIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Vis",
        UI = AliasMap.Switcher,
        Text = "      Visibility Check (Periksa Dinding)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSGVisCheck
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSGVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Prio",
        UI = AliasMap.Switcher,
        Text = "      Priority (Prioritas - 1:Center 2:Distance 3:HP 4:HP%)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        SwitcherText = {
          "Center",
          "Distance",
          "HP",
          "HP%"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGPrio or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGPrio = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Bone",
        UI = AliasMap.Switcher,
        Text = "      Bone Target (Target Tulang - 1:Head 2:Chest 3:Stomach 4:Pelvis)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        SwitcherText = {
          "Head",
          "Chest",
          "Stomach",
          "Pelvis"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGBone or 2
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGBone = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Cond",
        UI = AliasMap.Switcher,
        Text = "      Condition (Kondisi - 1:Aim when firing 2:Always aim)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        SwitcherText = {
          "Aim when firing",
          "Always aim"
        },
        SwitcherValue = {1, 2},
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGCond or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGCond = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Spd",
        UI = AliasMap.Slider,
        Text = "      Smoothing / Speed (Kehalusan / Kecepatan - 1-100)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGSpeed or 80
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_FOV",
        UI = AliasMap.Slider,
        Text = "      FOV Range (Rentang FOV - 1-100)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGFOV or 40
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_FOVColor",
        UI = AliasMap.Slider,
        Text = "      FOV Circle Color (Warna Lingkaran FOV)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 7,
        min = 1,
        max = 7,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGFOVColor or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGFOVColor = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_SG_Dist",
        UI = AliasMap.Slider,
        Text = "      Distance (Jarak - 1-100m)",
        ExpandHandle = "ModMenu_AT_SG_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSGDist or 30
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSGDist = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "   ▶ Scoped Aimbot (All Weapons - If misaligned, toggle scope off/on)",
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.AimTouchScopeAll
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchScopeAll = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_IgKnock",
        UI = AliasMap.Switcher,
        Text = "      Ignore Knocked Enemies (Abaikan Musuh Knock)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchScopeIgKnock
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchScopeIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_IgBot",
        UI = AliasMap.Switcher,
        Text = "      Ignore Bots (Abaikan Bot)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchScopeIgBot
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchScopeIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Vis",
        UI = AliasMap.Switcher,
        Text = "      Visibility Check (Periksa Dinding)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchScopeVisCheck
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchScopeVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Prio",
        UI = AliasMap.Switcher,
        Text = "      Priority (Prioritas - 1:Center 2:Distance 3:HP 4:HP%)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        SwitcherText = {
          "Center",
          "Distance",
          "HP",
          "HP%"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopePrio or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopePrio = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Bone",
        UI = AliasMap.Switcher,
        Text = "      Bone Target (Target Tulang - 1:Head 2:Chest 3:Stomach 4:Pelvis)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        SwitcherText = {
          "Head",
          "Chest",
          "Stomach",
          "Pelvis"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopeBone or 2
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeBone = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Cond",
        UI = AliasMap.Switcher,
        Text = "      Condition (Kondisi - 1:Aim when firing 2:Always aim)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        SwitcherText = {
          "Aim when firing",
          "Always aim"
        },
        SwitcherValue = {1, 2},
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopeCond or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeCond = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Spd",
        UI = AliasMap.Slider,
        Text = "      Smoothing / Speed (Kehalusan / Kecepatan - 1-100)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopeSpeed or 40
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_FOV",
        UI = AliasMap.Slider,
        Text = "      FOV Range (Rentang FOV - 1-100)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopeFOV or 20
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_FOVColor",
        UI = AliasMap.Slider,
        Text = "      FOV Circle Color (Warna Lingkaran FOV)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 7,
        min = 1,
        max = 7,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopeFOVColor or 6
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeFOVColor = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Dist",
        UI = AliasMap.Slider,
        Text = "      Distance (Jarak - 1-500m)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return math.floor((_G.FufuModState.CustomTextData.AimTouchScopeDist or 300) / 5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeDist = v * 5
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Pred",
        UI = AliasMap.Slider,
        Text = "      Movement Prediction (Prediksi Gerakan)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopePred or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopePred = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_ScopeAll_Recoil",
        UI = AliasMap.Slider,
        Text = "      Auto Recoil Compensation (Kompenzasi Recoil Otomatis - set 3-4% for smooth)",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        MinValue = 0,
        MaxValue = 50,
        min = 0,
        max = 50,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchScopeRecoil or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchScopeRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_LessShake",
        UI = AliasMap.Switcher,
        Text = "      Anti OverHead",
        ExpandHandle = "ModMenu_AT_ScopeAll_Ex",
        GetFunc = function()
          return _G.FufuModConfig.LessShake
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LessShake = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "   ▶ Scoped Aimbot (Sniper Rifles Only)",
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.AimTouchScopeSniper
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchScopeSniper = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_IgKnock",
        UI = AliasMap.Switcher,
        Text = "      Ignore Knocked Enemies (Abaikan Musuh Knock)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSniperIgKnock
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSniperIgKnock = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_IgBot",
        UI = AliasMap.Switcher,
        Text = "      Ignore Bots (Abaikan Bot)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSniperIgBot
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSniperIgBot = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Vis",
        UI = AliasMap.Switcher,
        Text = "      Visibility Check (Periksa Dinding)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        GetFunc = function()
          return _G.FufuModConfig.AimTouchSniperVisCheck
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchSniperVisCheck = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Prio",
        UI = AliasMap.Switcher,
        Text = "      Priority (Prioritas - 1:Center 2:Distance 3:HP 4:HP%)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        SwitcherText = {
          "Center",
          "Distance",
          "HP",
          "HP%"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperPrio or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperPrio = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Bone",
        UI = AliasMap.Switcher,
        Text = "      Bone Target (Target Tulang - 1:Head 2:Chest 3:Stomach 4:Pelvis)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        SwitcherText = {
          "Head",
          "Chest",
          "Stomach",
          "Pelvis"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4
        },
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperBone or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperBone = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Cond",
        UI = AliasMap.Switcher,
        Text = "      Condition (Kondisi - 1:Aim when firing 2:Open Scope Aim)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        SwitcherText = {
          "Aim when firing",
          "Open Scope Aim"
        },
        SwitcherValue = {1, 2},
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperCond or 2
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperCond = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Spd",
        UI = AliasMap.Slider,
        Text = "      Smoothing / Speed (Kehalusan / Kecepatan - 1-100)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperSpeed or 30
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperSpeed = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_FOV",
        UI = AliasMap.Slider,
        Text = "      FOV Range (Rentang FOV - 1-100)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperFOV or 20
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_FOVColor",
        UI = AliasMap.Slider,
        Text = "      FOV Circle Color (Warna Lingkaran FOV)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 7,
        min = 1,
        max = 7,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperFOVColor or 4
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperFOVColor = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Dist",
        UI = AliasMap.Slider,
        Text = "      Distance (Jarak - 1-500m)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return math.floor((_G.FufuModState.CustomTextData.AimTouchSniperDist or 400) / 5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperDist = v * 5
          return true
        end
      },
      {
        Key = "ModMenu_AT_Sniper_Pred",
        UI = AliasMap.Slider,
        Text = "      Movement Prediction (Prediksi Gerakan - 0-100)",
        ExpandHandle = "ModMenu_AT_Sniper_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchSniperPred or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchSniperPred = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "   ▶ Mortar Aimbot",
        ExpandHandle = "ModMenu_AT_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.AimTouchMortar
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.AimTouchMortar = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_Pred",
        UI = AliasMap.Slider,
        Text = "      Prediction Value (Nilai Prediksi)",
        ExpandHandle = "ModMenu_AT_Mortar_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchMortarPred or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchMortarPred = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_FOV",
        UI = AliasMap.Slider,
        Text = "      FOV Range (Rentang FOV - 1-360)",
        ExpandHandle = "ModMenu_AT_Mortar_Ex",
        MinValue = 1,
        MaxValue = 360,
        min = 1,
        max = 360,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchMortarFOV or 360
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchMortarFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_AT_Mortar_FOVColor",
        UI = AliasMap.Slider,
        Text = "      FOV Circle Color (Warna Lingkaran FOV)",
        ExpandHandle = "ModMenu_AT_Mortar_Ex",
        MinValue = 1,
        MaxValue = 7,
        min = 1,
        max = 7,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.AimTouchMortarFOVColor or 5
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.AimTouchMortarFOVColor = v
          return true
        end
      },
      {
        Key = "ModMenu_FovCircle",
        UI = AliasMap.Switcher,
        Text = "▶ Show Aimbot FOV Circle",
        GetFunc = function()
          return _G.FufuModConfig.EspFovCircle
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspFovCircle = v
          return true
        end
      },
      {
        Key = "ModMenu_HRecoil_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Horizontal Recoil Reduction (Drop attachments and re-equip if still recoil)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.CustomHRecoil
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.CustomHRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_HRecoil_Val",
        UI = AliasMap.Slider,
        Text = "   Horizontal Recoil Value (0% : Less Recoil)",
        ExpandHandle = "ModMenu_HRecoil_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return math.floor(((_G.FufuModState.CustomTextData.HRecoil or 0.3) - 0.3) / 4.7 * 100 + 0.5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.HRecoil = 0.3 + v / 100.0 * 4.7
          return true
        end
      },
      {
        Key = "ModMenu_VRecoil_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ Vertical Recoil Reduction (Drop attachments and re-equip if still recoil)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.CustomVRecoil
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.CustomVRecoil = v
          return true
        end
      },
      {
        Key = "ModMenu_VRecoil_Val",
        UI = AliasMap.Slider,
        Text = "   Vertical Recoil Value (0% : Less Recoil)",
        ExpandHandle = "ModMenu_VRecoil_Ex",
        MinValue = 0,
        MaxValue = 100,
        min = 0,
        max = 100,
        GetFunc = function()
          return math.floor(((_G.FufuModState.CustomTextData.VRecoil or 0.3) - 0.3) / 4.7 * 100 + 0.5)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.VRecoil = 0.3 + v / 100.0 * 4.7
          return true
        end
      }
    }
    local StackESPVisual = {
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#SETTING ESP",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_ESP1",
        UI = AliasMap.Switcher,
        Text = "ESP AUTO (SIMPLE MODE)",
        GetFunc = function()
          return _G.FufuModConfig.EspVip
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspVip = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP2",
        UI = AliasMap.Switcher,
        Text = "ESP RANGE",
        GetFunc = function()
          if _G.FufuModConfig.EspDistance == nil then
            _G.FufuModConfig.EspDistance = false
          end
          return _G.FufuModConfig.EspDistance
        end,
        SetFunc = function(c, v)
          if v == true then
            _G.FufuModConfig.EspDistance = true
          else
            _G.FufuModConfig.EspDistance = false
          end
          return true
        end
      },
      {
        Key = "ModMenu_ESP3",
        UI = AliasMap.Switcher,
        Text = "HEALTH V1 (VISCEK)",
        GetFunc = function()
          return _G.FufuModConfig.EspVipPro
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspVipPro = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP4",
        UI = AliasMap.Switcher,
        Text = "ESP MARK - 360 Radar",
        GetFunc = function()
          return _G.FufuModConfig.EspRadar
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspRadar = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP5",
        UI = AliasMap.Switcher,
        Text = "ESP BOX FRAME",
        GetFunc = function()
          return _G.FufuModConfig.Esp5
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.Esp5 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP6",
        UI = AliasMap.Switcher,
        Text = "ESP HEAD (VISCEK)",
        GetFunc = function()
          return _G.FufuModConfig.Esp6
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.Esp6 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESP8",
        UI = AliasMap.Switcher,
        Text = "ESP HEALTH V2",
        GetFunc = function()
          return _G.FufuModConfig.Esp8
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.Esp8 = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPAntenna",
        UI = AliasMap.Switcher,
        Text = "ESP LINE ANTENA",
        GetFunc = function()
          return _G.FufuModConfig.EspAntenna
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspAntenna = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPName",
        UI = AliasMap.Switcher,
        Text = "ESP NAME (VISCEK)",
        GetFunc = function()
          return _G.FufuModConfig.EspName
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspName = v
          return true
        end
      },
      {
        Key = "ModMenu_ESPThrowable_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ ESP THROWABLE (Grenade, Smoke, Molotov)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.ThrowableEnabled
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.ThrowableEnabled = v
          return true
        end
      },
      {
        Key = "ModMenu_Throwable_Grenade",
        UI = AliasMap.TitleSwitcher,
        Text = "   Grenade",
        ExpandHandle = "ModMenu_ESPThrowable_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.ThrowableGrenade
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.ThrowableGrenade = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Throwable_ColorGrenade", "Warna Grenade", "ThrowableColor_Grenade", "ModMenu_Throwable_Grenade", 4),
      {
        Key = "ModMenu_Throwable_Smoke",
        UI = AliasMap.TitleSwitcher,
        Text = "   Smoke",
        ExpandHandle = "ModMenu_ESPThrowable_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.ThrowableSmoke
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.ThrowableSmoke = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Throwable_ColorSmoke", "Warna Smoke", "ThrowableColor_Smoke", "ModMenu_Throwable_Smoke", 4),
      {
        Key = "ModMenu_Throwable_Molotov",
        UI = AliasMap.TitleSwitcher,
        Text = "   Molotov",
        ExpandHandle = "ModMenu_ESPThrowable_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.ThrowableMolotov
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.ThrowableMolotov = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Throwable_ColorMolotov", "Warna Molotov", "ThrowableColor_Molotov", "ModMenu_Throwable_Molotov", 4),
      {
        Key = "ModMenu_Throwable_Timer",
        UI = AliasMap.Switcher,
        Text = "   Timer Scan Throwable",
        ExpandHandle = "ModMenu_ESPThrowable_Ex",
        SwitcherText = {
          "Always On",
          "Per 10 Detik",
          "Per 20 Detik"
        },
        SwitcherValue = {
          0,
          10,
          20
        },
        GetFunc = function()
          return _G.FufuModConfig.ThrowableScanMode or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.ThrowableScanMode = v
          return true
        end
      },
      {
        Key = "ModMenu_WeowESP_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ NEW ESP (V3)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.EspV2Enabled == true
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspV2Enabled = v == true
          if _G.ClearVisionV2Sync then
            pcall(_G.ClearVisionV2Sync)
          end
          return true
        end
      },
      {
        Key = "ModMenu_WeowESP_Counter",
        UI = AliasMap.Switcher,
        Text = "   PLAYER / BOT COUNTER",
        ExpandHandle = "ModMenu_WeowESP_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspV2Counter ~= false
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspV2Counter = v == true
          if _G.ClearVisionV2Update then
            pcall(_G.ClearVisionV2Update)
          end
          return true
        end
      },
      MakeColorSwitcher("ModMenu_WeowESP_ColorCount1", "Color Count 1 (PLAYER)", "EspV2ColorCount1", "ModMenu_WeowESP_Ex", 1),
      MakeColorSwitcher("ModMenu_WeowESP_ColorCount2", "Color Count 2 (BOT)", "EspV2ColorCount2", "ModMenu_WeowESP_Ex", 3),
      {
        Key = "ModMenu_WeowESP_Name",
        UI = AliasMap.Switcher,
        Text = "   PLAYER NAME",
        ExpandHandle = "ModMenu_WeowESP_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspV2Name ~= false
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspV2Name = v == true
          if _G.ClearVisionV2Update then
            pcall(_G.ClearVisionV2Update)
          end
          return true
        end
      },
      MakeColorSwitcher("ModMenu_WeowESP_ColorName", "Color Name", "EspV2ColorName", "ModMenu_WeowESP_Ex", 2),
      {
        Key = "ModMenu_WeowESP_Health",
        UI = AliasMap.Switcher,
        Text = "   HEALTH BLOCKS",
        ExpandHandle = "ModMenu_WeowESP_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspV2Health ~= false
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspV2Health = v == true
          if _G.ClearVisionV2Update then
            pcall(_G.ClearVisionV2Update)
          end
          return true
        end
      },
      MakeColorSwitcher("ModMenu_WeowESP_ColorHealth", "Color Health", "EspV2ColorHealth", "ModMenu_WeowESP_Ex", 4),
      {
        Key = "ModMenu_WeowESP_Bracket",
        UI = AliasMap.Switcher,
        Text = "   ESP / BOX",
        ExpandHandle = "ModMenu_WeowESP_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspV2Bracket ~= false
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspV2Bracket = v == true
          if _G.ClearVisionV2Update then
            pcall(_G.ClearVisionV2Update)
          end
          return true
        end
      },
      MakeColorSwitcher("ModMenu_WeowESP_ColorBox", "Color Box", "EspV2ColorBox", "ModMenu_WeowESP_Ex", 1),
      {
        Key = "ModMenu_WeowESP_Snap",
        UI = AliasMap.Switcher,
        Text = "   ESP LINE",
        ExpandHandle = "ModMenu_WeowESP_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspV2SnapLine == true
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspV2SnapLine = v == true
          if _G.ClearVisionV2Update then
            pcall(_G.ClearVisionV2Update)
          end
          return true
        end
      },
      MakeColorSwitcher("ModMenu_WeowESP_ColorLine", "Color Line", "EspV2ColorLine", "ModMenu_WeowESP_Ex", 5),
      {
        Key = "ModMenu_ESPVehicle_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ ESP VEHICLE (Kendaraan)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleEnabled
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleEnabled = v
          return true
        end
      },
      {
        Key = "ModMenu_Vehicle_Dacia",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan Dacia",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowDacia
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowDacia = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorDacia", "Warna Dacia", "VehicleColor_Dacia", "ModMenu_Vehicle_Dacia", 4),
      {
        Key = "ModMenu_Vehicle_UAZ",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan UAZ",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowUAZ
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowUAZ = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorUAZ", "Warna UAZ", "VehicleColor_UAZ", "ModMenu_Vehicle_UAZ", 4),
      {
        Key = "ModMenu_Vehicle_Buggy",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan Buggy",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowBuggy
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowBuggy = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorBuggy", "Warna Buggy", "VehicleColor_Buggy", "ModMenu_Vehicle_Buggy", 4),
      {
        Key = "ModMenu_Vehicle_Coupe",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan Coupe RB",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowCoupe
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowCoupe = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorCoupe", "Warna Coupe", "VehicleColor_Coupe", "ModMenu_Vehicle_Coupe", 4),
      {
        Key = "ModMenu_Vehicle_Mirado",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan Mirado",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowMirado
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowMirado = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorMirado", "Warna Mirado", "VehicleColor_Mirado", "ModMenu_Vehicle_Mirado", 4),
      {
        Key = "ModMenu_Vehicle_Motor",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan Motor/Scooter",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowMotor
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowMotor = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorMotor", "Warna Motor", "VehicleColor_Motor", "ModMenu_Vehicle_Motor", 4),
      {
        Key = "ModMenu_Vehicle_Other",
        UI = AliasMap.TitleSwitcher,
        Text = "   Tampilkan Lainnya",
        ExpandHandle = "ModMenu_ESPVehicle_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.VehicleShowOther
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.VehicleShowOther = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Vehicle_ColorOther", "Warna Lainnya", "VehicleColor_Other", "ModMenu_Vehicle_Other", 4),
      {
        Key = "ModMenu_ESPLoot_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ ESP LOOT (Senjata & Equipment)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.EspLoot
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspLoot = v
          return true
        end
      },
      {
        Key = "ModMenu_Loot_M416",
        UI = AliasMap.TitleSwitcher,
        Text = "   M416",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowM416
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowM416 = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorM416", "Warna M416", "LootColor_M416", "ModMenu_Loot_M416", 4),
      {
        Key = "ModMenu_Loot_AUG",
        UI = AliasMap.TitleSwitcher,
        Text = "   AUG",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowAUG
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowAUG = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorAUG", "Warna AUG", "LootColor_AUG", "ModMenu_Loot_AUG", 4),
      {
        Key = "ModMenu_Loot_AKM",
        UI = AliasMap.TitleSwitcher,
        Text = "   AKM",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowAKM
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowAKM = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorAKM", "Warna AKM", "LootColor_AKM", "ModMenu_Loot_AKM", 4),
      {
        Key = "ModMenu_Loot_M24",
        UI = AliasMap.TitleSwitcher,
        Text = "   M249",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowM24
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowM24 = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorM24", "Warna M24", "LootColor_M24", "ModMenu_Loot_M24", 4),
      {
        Key = "ModMenu_Loot_UMP",
        UI = AliasMap.TitleSwitcher,
        Text = "   UMP45",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowUMP
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowUMP = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorUMP", "Warna UMP", "LootColor_UMP", "ModMenu_Loot_UMP", 4),
      {
        Key = "ModMenu_Loot_DBS",
        UI = AliasMap.TitleSwitcher,
        Text = "   DBS",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowDBS
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowDBS = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorDBS", "Warna DBS", "LootColor_DBS", "ModMenu_Loot_DBS", 4),
      {
        Key = "ModMenu_Loot_S12K",
        UI = AliasMap.TitleSwitcher,
        Text = "   S12K",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowS12K
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowS12K = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorS12K", "Warna S12K", "LootColor_S12K", "ModMenu_Loot_S12K", 4),
      {
        Key = "ModMenu_Loot_Vest3",
        UI = AliasMap.TitleSwitcher,
        Text = "   Vest Lv3",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowVest3
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowVest3 = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorVest3", "Warna Vest Lv 3", "LootColor_Vest3", "ModMenu_Loot_Vest3", 4),
      {
        Key = "ModMenu_Loot_Helmet3",
        UI = AliasMap.TitleSwitcher,
        Text = "   Helm Lv 3",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowHelmet3
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowHelmet3 = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorHelmet3", "Warna Helm Lv3", "LootColor_Helmet3", "ModMenu_Loot_Helmet3", 4),
      {
        Key = "ModMenu_Loot_Bag3",
        UI = AliasMap.TitleSwitcher,
        Text = "   Bag Lv 3",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.LootShowBag3
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootShowBag3 = v
          return true
        end
      },
      MakeColorSwitcher("ModMenu_Loot_ColorBag3", "Warna Bag Lv3", "LootColor_Bag3", "ModMenu_Loot_Bag3", 4),
      {
        Key = "ModMenu_Loot_Timer",
        UI = AliasMap.Switcher,
        Text = "   Timer Scan Loot",
        ExpandHandle = "ModMenu_ESPLoot_Ex",
        SwitcherText = {
          "Always On",
          "Per 10 Detik",
          "Per 20 Detik"
        },
        SwitcherValue = {
          0,
          10,
          20
        },
        GetFunc = function()
          return _G.FufuModConfig.LootScanMode or 0
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.LootScanMode = v
          return true
        end
      },
      {
        Key = "ModMenu_EspStatic_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ ESP STATIC (Info Musuh)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.EspStatic
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspStatic = v
          return true
        end
      },
      {
        Key = "ModMenu_EspEnemyCount",
        UI = AliasMap.Switcher,
        Text = "   ESP ENEMY COUNT",
        ExpandHandle = "ModMenu_EspStatic_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspEnemyCount
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspEnemyCount = v
          return true
        end
      },
      {
        Key = "ModMenu_EspWeaponStatus",
        UI = AliasMap.Switcher,
        Text = "   ESP WEAPON & STATUS ENEMY",
        ExpandHandle = "ModMenu_EspStatic_Ex",
        GetFunc = function()
          return _G.FufuModConfig.EspWeaponStatus
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.EspWeaponStatus = v
          return true
        end
      }
    }
    local StackCombatGraphic = {
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#SETTING ETC",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Ipad_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ iPad View (Tampilan iPad)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.IpadView
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.IpadView = v
          return true
        end
      },
      {
        Key = "ModMenu_Ipad_FOV",
        UI = AliasMap.Slider,
        Text = "   FOV Angle (Sudut Pandang)",
        ExpandHandle = "ModMenu_Ipad_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return (_G.FufuModState.CustomTextData.IpadViewFOV or 120) - 90
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.IpadViewFOV = 90 + v
          return true
        end
      },
      {
        Key = "ModMenu_IpadVeh_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ iPad View Vehicle",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.IpadViewVehicle
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.IpadViewVehicle = v
          return true
        end
      },
      {
        Key = "ModMenu_IpadVeh_FOV",
        UI = AliasMap.Slider,
        Text = "   Vehicle FOV Angle",
        ExpandHandle = "ModMenu_IpadVeh_Ex",
        MinValue = 1,
        MaxValue = 100,
        min = 1,
        max = 100,
        GetFunc = function()
          return (_G.FufuModState.CustomTextData.IpadViewVehicleFOV or 120) - 90
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.IpadViewVehicleFOV = 90 + v
          return true
        end
      },
      {
        Key = "ModMenu_IpadScope_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ iPad View Scope",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.IpadViewScope
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.IpadViewScope = v
          return true
        end
      },
      {
        Key = "ModMenu_IpadScope_FOV",
        UI = AliasMap.Slider,
        Text = "   Scope FOV (30-120)",
        ExpandHandle = "ModMenu_IpadScope_Ex",
        MinValue = 30,
        MaxValue = 120,
        min = 30,
        max = 120,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.IpadViewScopeFOV or 60
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.IpadViewScopeFOV = v
          return true
        end
      },
      {
        Key = "ModMenu_165FPS",
        UI = AliasMap.Switcher,
        Text = "Unlock 165 FPS (If turning off, will take effect next match)",
        GetFunc = function()
          return _G.FufuModConfig.UnlockFPS
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.UnlockFPS = v
          if v then
            _G.FufuModState.GraphicsUnlocked = false
          end
          return true
        end
      },
      {
        Key = "ModMenu_RemoveFog",
        UI = AliasMap.Switcher,
        Text = "Remove Fog (Hilangkan Kabut - If turning off, will take effect next match)",
        GetFunc = function()
          return _G.FufuModConfig.RemoveFog
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.RemoveFog = v
          return true
        end
      },
      {
        Key = "ModMenu_RemoveGrass",
        UI = AliasMap.Switcher,
        Text = "Remove Grass (Hilangkan Rumput - If turning off, will take effect next match)",
        GetFunc = function()
          return _G.FufuModConfig.RemoveGrass
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.RemoveGrass = v
          return true
        end
      }
    }
    local StackSkinMod = {
      {
        Key = "ModMenu_Skin_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ SKIN MOD (SKIN HACK)",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.ModSkin
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.ModSkin = v
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#OUTFIT 90 SKIN",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Skin_Suit",
        UI = AliasMap.Slider,
        Text = "   » SUIT SKIN [1-90]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 90,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinSuit or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinSuit = v
          if _G.OutfitSkins and _G.OutfitSkins.Suit[v] then
            _G.OutfitMap.Suit = _G.OutfitSkins.Suit[v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#BAG & HELM 33 SKIN",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Skin_Bag",
        UI = AliasMap.Slider,
        Text = "   » BAG SKIN [1-19]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 19,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinBag or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinBag = v
          if _G.OutfitSkins and _G.OutfitSkins.Bag[v] then
            _G.OutfitMap.Bag = _G.OutfitSkins.Bag[v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Helmet",
        UI = AliasMap.Slider,
        Text = "   » HELMET SKIN [1-14]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 14,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinHelmet or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinHelmet = v
          if _G.OutfitSkins and _G.OutfitSkins.Helmet[v] then
            _G.OutfitMap.Helmet = _G.OutfitSkins.Helmet[v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Gloves",
        UI = AliasMap.Title,
        Text = "#GLOVES SKIN",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Skin_Gloves",
        UI = AliasMap.Slider,
        Text = "   » GLOVES SKIN [1-3]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 3,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinGloves or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinGloves = v
          if _G.OutfitSkins.Gloves and _G.OutfitSkins.Gloves[v] then
            _G.OutfitMap.Gloves = _G.OutfitSkins.Gloves[v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider2",
        UI = AliasMap.Title,
        Text = "#GLIDER & PARACHUTE SKIN",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Slider,
        Text = "   » GLIDER SKIN [1-1]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 1,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinGlider or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinGlider = v
          if _G.OutfitSkins.Glider and _G.OutfitSkins.Glider[v] then
            _G.OutfitMap.Glider = _G.OutfitSkins.Glider[v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Parachute",
        UI = AliasMap.Slider,
        Text = "   » PARACHUTE SKIN [1-1]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 1,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinParachute or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinParachute = v
          if _G.OutfitSkins.Parachute and _G.OutfitSkins.Parachute[v] then
            _G.OutfitMap.Parachute = _G.OutfitSkins.Parachute[v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#WEAPON 83 SKIN",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Skin_M416",
        UI = AliasMap.Slider,
        Text = "   » M416 SKIN [1-11]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 11,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinM416 or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinM416 = v
          if _G.skinIdMappings[101004] and _G.skinIdMappings[101004][v] then
            _G.WeaponSkinMap[101004] = _G.skinIdMappings[101004][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_AKM",
        UI = AliasMap.Slider,
        Text = "   » AKM SKIN [1-8]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 8,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinAKM or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinAKM = v
          if _G.skinIdMappings[101001] and _G.skinIdMappings[101001][v] then
            _G.WeaponSkinMap[101001] = _G.skinIdMappings[101001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_SCAR",
        UI = AliasMap.Slider,
        Text = "   » SCAR-L SKIN [1-8]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 8,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinSCAR or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinSCAR = v
          if _G.skinIdMappings[101003] and _G.skinIdMappings[101003][v] then
            _G.WeaponSkinMap[101003] = _G.skinIdMappings[101003][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_M762",
        UI = AliasMap.Slider,
        Text = "   » BERYL M762 SKIN [1-9]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 9,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinM762 or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinM762 = v
          if _G.skinIdMappings[101008] and _G.skinIdMappings[101008][v] then
            _G.WeaponSkinMap[101008] = _G.skinIdMappings[101008][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_AUG",
        UI = AliasMap.Slider,
        Text = "   » AUG SKIN [1-9]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 9,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinAUG or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinAUG = v
          if _G.skinIdMappings[101006] and _G.skinIdMappings[101006][v] then
            _G.WeaponSkinMap[101006] = _G.skinIdMappings[101006][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Honey",
        UI = AliasMap.Slider,
        Text = "   » HONEY BADGER SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinHoney or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinHoney = v
          if _G.skinIdMappings[101012] and _G.skinIdMappings[101012][v] then
            _G.WeaponSkinMap[101012] = _G.skinIdMappings[101012][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_QBZ",
        UI = AliasMap.Slider,
        Text = "   » QBZ SKIN [1-3]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 3,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinQBZ or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinQBZ = v
          if _G.skinIdMappings[101007] and _G.skinIdMappings[101007][v] then
            _G.WeaponSkinMap[101007] = _G.skinIdMappings[101007][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_ASM",
        UI = AliasMap.Slider,
        Text = "   » ASM ABAKAN SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinASM or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinASM = v
          if _G.skinIdMappings[101101] and _G.skinIdMappings[101101][v] then
            _G.WeaponSkinMap[101101] = _G.skinIdMappings[101101][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_ACE32",
        UI = AliasMap.Slider,
        Text = "   » ACE32 SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinACE32 or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinACE32 = v
          if _G.skinIdMappings[101102] and _G.skinIdMappings[101102][v] then
            _G.WeaponSkinMap[101102] = _G.skinIdMappings[101102][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_UMP",
        UI = AliasMap.Slider,
        Text = "   » UMP45 SKIN [1-6]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 6,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinUMP or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinUMP = v
          if _G.skinIdMappings[102002] and _G.skinIdMappings[102002][v] then
            _G.WeaponSkinMap[102002] = _G.skinIdMappings[102002][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_UZI",
        UI = AliasMap.Slider,
        Text = "   » UZI SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinUZI or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinUZI = v
          if _G.skinIdMappings[102001] and _G.skinIdMappings[102001][v] then
            _G.WeaponSkinMap[102001] = _G.skinIdMappings[102001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Vector",
        UI = AliasMap.Slider,
        Text = "   » VECTOR SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinVector or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinVector = v
          if _G.skinIdMappings[102003] and _G.skinIdMappings[102003][v] then
            _G.WeaponSkinMap[102003] = _G.skinIdMappings[102003][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_BIZON",
        UI = AliasMap.Slider,
        Text = "   » BIZON-19 SKIN [1-1]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 1,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinBIZON or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinBIZON = v
          if _G.skinIdMappings[102005] and _G.skinIdMappings[102005][v] then
            _G.WeaponSkinMap[102005] = _G.skinIdMappings[102005][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Groza",
        UI = AliasMap.Slider,
        Text = "   » GROZA SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinGroza or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinGroza = v
          if _G.skinIdMappings[101005] and _G.skinIdMappings[101005][v] then
            _G.WeaponSkinMap[101005] = _G.skinIdMappings[101005][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Kar98K",
        UI = AliasMap.Slider,
        Text = "   » KAR98K SKIN [1-3]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 3,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinKar98K or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinKar98K = v
          if _G.skinIdMappings[103001] and _G.skinIdMappings[103001][v] then
            _G.WeaponSkinMap[103001] = _G.skinIdMappings[103001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_M24",
        UI = AliasMap.Slider,
        Text = "   » M24 SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinM24 or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinM24 = v
          if _G.skinIdMappings[103002] and _G.skinIdMappings[103002][v] then
            _G.WeaponSkinMap[103002] = _G.skinIdMappings[103002][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_AWM",
        UI = AliasMap.Slider,
        Text = "   » AWM SKIN [1-4]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 4,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinAWM or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinAWM = v
          if _G.skinIdMappings[103003] and _G.skinIdMappings[103003][v] then
            _G.WeaponSkinMap[103003] = _G.skinIdMappings[103003][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_AMR",
        UI = AliasMap.Slider,
        Text = "   » AMR SKIN [1-3]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 3,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinAMR or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinAMR = v
          if _G.skinIdMappings[103012] and _G.skinIdMappings[103012][v] then
            _G.WeaponSkinMap[103012] = _G.skinIdMappings[103012][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_S12K",
        UI = AliasMap.Slider,
        Text = "   » S12K SKIN [1-2]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 2,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinS12K or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinS12K = v
          if _G.skinIdMappings[104003] and _G.skinIdMappings[104003][v] then
            _G.WeaponSkinMap[104003] = _G.skinIdMappings[104003][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_DBS",
        UI = AliasMap.Slider,
        Text = "   » DBS SKIN [1-3]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 3,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinDBS or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinDBS = v
          if _G.skinIdMappings[104004] and _G.skinIdMappings[104004][v] then
            _G.WeaponSkinMap[104004] = _G.skinIdMappings[104004][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#VEHICLE 326 SKIN",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_Skin_Dacia",
        UI = AliasMap.Slider,
        Text = "   » DACIA SKIN [1-90]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 90,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinDacia or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinDacia = v
          if _G.VehicleSkins[1903001] and _G.VehicleSkins[1903001][v] then
            _G.VehicleSkinMap[1903001] = _G.VehicleSkins[1903001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_UAZ",
        UI = AliasMap.Slider,
        Text = "   » UAZ SKIN [1-90]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 90,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinUAZ or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinUAZ = v
          if _G.VehicleSkins[1908001] and _G.VehicleSkins[1908001][v] then
            _G.VehicleSkinMap[1908001] = _G.VehicleSkins[1908001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Coupe",
        UI = AliasMap.Slider,
        Text = "   » COUPE RB SKIN [1-70]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 70,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinCoupe or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinCoupe = v
          if _G.VehicleSkins[1961001] and _G.VehicleSkins[1961001][v] then
            _G.VehicleSkinMap[1961001] = _G.VehicleSkins[1961001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Buggy",
        UI = AliasMap.Slider,
        Text = "   » BUGGY SKIN [1-50]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 50,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinBuggy or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinBuggy = v
          if _G.VehicleSkins[1907001] and _G.VehicleSkins[1907001][v] then
            _G.VehicleSkinMap[1907001] = _G.VehicleSkins[1907001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Mirado",
        UI = AliasMap.Slider,
        Text = "   » MIRADO SKIN [1-27]",
        ExpandHandle = "ModMenu_Skin_Ex",
        MinValue = 1,
        MaxValue = 27,
        GetFunc = function()
          return _G.FufuModState.CustomTextData.SkinMirado or 1
        end,
        SetFunc = function(c, v)
          _G.FufuModState.CustomTextData.SkinMirado = v
          if _G.VehicleSkins[1915001] and _G.VehicleSkins[1915001][v] then
            _G.VehicleSkinMap[1915001] = _G.VehicleSkins[1915001][v]
          end
          return true
        end
      },
      {
        Key = "ModMenu_Deadbox_Ex",
        UI = AliasMap.TitleSwitcher,
        Text = "▶ DEADBOX SKIN",
        ExpandIndex = 0,
        GetFunc = function()
          return _G.FufuModConfig.DeadboxEnabled
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.DeadboxEnabled = v
          return true
        end
      },
      {
        Key = "ModMenu_Deadbox_Delay",
        UI = AliasMap.Slider,
        Text = "   DEADBOX DELAY (Detik - 0.1-5.0)",
        ExpandHandle = "ModMenu_Deadbox_Ex",
        MinValue = 1,
        MaxValue = 50,
        min = 1,
        max = 50,
        GetFunc = function()
          return math.floor((_G.FufuModState.DeadboxDelay or 2.0) * 10)
        end,
        SetFunc = function(c, v)
          _G.FufuModState.DeadboxDelay = v / 10.0
          return true
        end
      },
      {
        Key = "ModMenu_KillCounter",
        UI = AliasMap.Switcher,
        Text = "KILL MESSEGE",
        GetFunc = function()
          return _G.FufuModConfig.KillCounterEnabled
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.KillCounterEnabled = v
          if v then
            _G.ForceEnableKillCounterUI()
          end
          return true
        end
      }
    }
    local StackColorMod = {
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#SETTING WALLHACK",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "ModMenu_WallColor",
        UI = AliasMap.Switcher,
        Text = "Wallhack & Color (No Visibile & Visible)",
        GetFunc = function()
          return _G.FufuModConfig.Wallhack
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.Wallhack = v
          _G.FufuModConfig.ColorBodyNew = v
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#COLOR SETTING",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "COLOR_Visible",
        UI = AliasMap.Switcher,
        Text = "Visible Color (ESP & WH)",
        SwitcherText = {
          "Red",
          "White",
          "Yellow",
          "Green",
          "Cyan",
          "Blue",
          "Purple"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4,
          5,
          6,
          7
        },
        GetFunc = function()
          return _G.ColorConfig.VisibleColor
        end,
        SetFunc = function(_, v)
          _G.ColorConfig.VisibleColor = v
          _G.SaveModSettings()
          return true
        end
      },
      {
        Key = "COLOR_Invisible",
        UI = AliasMap.Switcher,
        Text = "Invisible Color (ESP & WH)",
        SwitcherText = {
          "Red",
          "White",
          "Yellow",
          "Green",
          "Cyan",
          "Blue",
          "Purple"
        },
        SwitcherValue = {
          1,
          2,
          3,
          4,
          5,
          6,
          7
        },
        GetFunc = function()
          return _G.ColorConfig.InvisibleColor
        end,
        SetFunc = function(_, v)
          _G.ColorConfig.InvisibleColor = v
          _G.SaveModSettings()
          return true
        end
      },
      {
        Key = "COLOR_Brightness",
        UI = AliasMap.Slider,
        Text = "Brightness (1-50)",
        Min = 1,
        Max = 50,
        Step = 1,
        GetFunc = function()
          return _G.ColorConfig.Brightness
        end,
        SetFunc = function(_, v)
          _G.ColorConfig.Brightness = v
          _G.SaveModSettings()
          return true
        end
      },
      {
        Key = "ModMenu_Skin_Glider",
        UI = AliasMap.Title,
        Text = "#OTHER COLOR",
        ExpandHandle = "ModMenu_Skin3_Ex"
      },
      {
        Key = "COLOR_Glow",
        UI = AliasMap.Slider,
        Text = "Glow Intensity (0-10) (WH)",
        Min = 0,
        Max = 10,
        Step = 0.5,
        GetFunc = function()
          return _G.ColorConfig.Glow
        end,
        SetFunc = function(_, v)
          _G.ColorConfig.Glow = v
          _G.SaveModSettings()
          return true
        end
      },
      {
        Key = "ModMenu_WhiteBody",
        UI = AliasMap.Switcher,
        Text = "White Body (Tubuh Putih)",
        GetFunc = function()
          return _G.FufuModConfig.WhiteBody
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.WhiteBody = v
          return true
        end
      },
      {
        Key = "ModMenu_BlackSky",
        UI = AliasMap.Switcher,
        Text = "Black Sky (Langit Hitam)",
        GetFunc = function()
          return _G.FufuModConfig.BlackSky
        end,
        SetFunc = function(c, v)
          _G.FufuModConfig.BlackSky = v
          return true
        end
      }
    }
    local StackAutoFeedback = {
      {
        Key = "ModMenu_AutoFeedback_X1",
        UI = AliasMap.Switcher,
        Text = "Auto Feedback",
        GetFunc = function()
          return _G.MWConfig and _G.MWConfig.AutoFeedbackEnabled == true
        end,
        SetFunc = function(context, value)
          if value == nil then
            value = context
          end
          if _G.ultimateAutoFeedback then
            return _G.ultimateAutoFeedback.SetEnabled(value)
          end
          return false
        end
      },
      {
        Key = "ModMenu_OrderVIP_X1",
        UI = AliasMap.Switcher,
        Text = "ORDER VIP",
        GetFunc = function()
          return false
        end,
        SetFunc = function()
          pcall(function()
            local Web = require("client.slua.logic.url.logic_webview_sdk")
            if Web and Web.OpenURL then
              Web:OpenURL("https://t.me/riskibambela")
            end
          end)
          return false
        end
      }
    }
    SettingPageDefine.ModMenu = {
      Key = "ModMenu",
      Text = "❮❮B A N❯❯",
      UIKey = "Setting_Page_Privacy",
      Category = {
        {
          Key = "Cat_ESP_Visual",
          Text = "❏ ESP VISUAL",
          Stack = StackESPVisual
        },
        {
          Key = "Cat_Aimbot",
          Text = "❏ AIMBOT ORIGINAL",
          Stack = StackAimbot
        },
        {
          Key = "Cat_Aimbot_Force",
          Text = "❏ AIMBOT FORCE",
          Stack = StackAimbotForce
        },
        {
          Key = "Cat_Combat_Graphic",
          Text = "❏ OPTIMEZE VISUAL",
          Stack = StackCombatGraphic
        },
        {
          Key = "Cat_SkinMod",
          Text = "❏ SKIN HACK",
          Stack = StackSkinMod
        },
        {
          Key = "Cat_ColorMod",
          Text = "❏ COLOR MOD",
          Stack = StackColorMod
        },
        {
          Key = "Cat_AutoFeedback",
          Text = "❏ AUTO FEEDBACK",
          Stack = StackAutoFeedback
        }
      }
    }
    table.insert(SettingCatalog, SettingPageDefine.ModMenu)
  end
  do
    local SettingPageDefine = require("client.logic.NewSetting.SettingPageDefine")
    local SettingCatalog = require("client.logic.NewSetting.SettingCatalog")
    local AliasMap = require("client.slua.umg.NewSetting.Item.AliasMap")
    _G.FufuModConfig = _G.FufuModConfig or {}
    _G.SkinZoneGuns = {
      {
        key = "M416",
        name = "M416",
        wid = 101004,
        ids = {
          1101004046,
          1101004062,
          1101004078,
          1101004086,
          1101004098,
          1101004138,
          1101004163,
          1101004201,
          1101004209,
          1101004218,
          1101004226,
          1101004236,
          1101004246,
          1101004034
        },
        names = {
          "Glacier-M416 (Lv.7)",
          "Joker Fool-M416 (Lv.7)",
          "Exotic Wanderer-M416 (Lv.7)",
          "Roaring Dragon-M416 (Lv.7)",
          "Call of the Wild-M416 (Lv.7)",
          "Tech Core-M416 (Lv.7)",
          "Tidal Court-M416 (Lv.8)",
          "Martial Soul Master-M416 (Lv.8)",
          "Sheltering Tide-M416 (Lv.8)",
          "Mecha Soul Shinobi-M416 (Lv.8)",
          "Sealed Nether-M416 (Lv.8)",
          "Tiger Roar Ink-M416 (Lv.8)",
          "Crimson Sky Sword-M416 (Lv.8)",
          "Golden Era-M416"
        }
      },
      {
        key = "AKM",
        name = "AKM",
        wid = 101001,
        ids = {
          1101001042,
          1101001063,
          1101001068,
          1101001089,
          1101001103,
          1101001116,
          1101001128,
          1101001143,
          1101001154,
          1101001174,
          1101001213,
          1101001231,
          1101001242,
          1101001249,
          1101001256,
          1101001265,
          1101001276
        },
        names = {
          "Ornate Relief-AKM (Lv.6)",
          "Raging Waves-AKM (Lv.7)",
          "White Tiger Roar-AKM (Lv.5)",
          "Frost Core-AKM (Lv.7)",
          "Block Dragon-AKM (Lv.7)",
          "Strange Night-AKM (Lv.7)",
          "Lucky Dragon King-AKM (Lv.7)",
          "Gold Medal Pirate-AKM (Lv.7)",
          "Fantasy Workshop-AKM (Lv.7)",
          "Tribal King-AKM (Lv.8)",
          "Star Sea Admiral-AKM (Lv.8)",
          "Playful Bunny-AKM (Lv.7)",
          "Decisive Day-AKM (Lv.8)",
          "Light and Dark Temple Luna-AKM (Lv.7)",
          "Light and Dark Temple Goldwing-AKM (Lv.7)",
          "Sand Shadow Kingdom-AKM (Lv.8)",
          "Rhythmic Light-AKM (Lv.8)"
        }
      },
      {
        key = "M16A4",
        name = "M16A4",
        wid = 101002,
        ids = {
          1101002156,
          1101002149,
          1101002142,
          1101002133,
          1101002125,
          1101002117
        },
        names = {
          "Sweet Prison-M16A4 (Lv.7)",
          "Jade Cloud-M16A4 (Lv.5)",
          "PUBG MOBILE x G-DRAGON - M16A4 (Lv.5)",
          "Mechagodzilla-M16A4 (Lv.5)",
          "Frozen Soul-M16A4 (Lv.5)",
          "Celestial Lamp-M16A4 (Lv.5)"
        }
      },
      {
        key = "SCAR",
        name = "SCAR",
        wid = 101003,
        ids = {
          1101003227,
          1101003219,
          1101003208,
          1101003195,
          1101003167,
          1101003146,
          1101003119,
          1101003099,
          1101003080,
          1101003070
        },
        names = {
          "Phoenix Radiance-SCAR-L (Lv.8)",
          "Soul Contract-SCAR-L (Lv.7)",
          "Dream Fantasy-SCAR-L (Lv.7)",
          "Neon Diva-SCAR-L (Lv.7)",
          "Blood Soul Emperor-SCAR-L (Lv.8)",
          "Fel Flora-SCAR-L (Lv.8)",
          "Magic Crystal-SCAR-L (Lv.7)",
          "Mystic Night-SCAR-L (Lv.7)",
          "Next Day Ops-SCAR-L (Lv.7)",
          "Magic Pumpkin-SCAR-L (Lv.7)"
        }
      },
      {
        key = "GROZA",
        name = "GROZA",
        wid = 101005,
        ids = {
          1101005098,
          1101005052,
          1101005038,
          1101005043,
          1101005090,
          1101005082
        },
        names = {
          "Crimson Lotus Godzilla-Groza (Lv.7)",
          "Styx Flames-Groza (Lv.7)",
          "Ryomen Sukuna-Groza (Lv.7)",
          "Radiant Battle-Groza (Lv.5)",
          "Ancient God Etching-GROZA (Lv.5)",
          "Nether Night Song-Groza (Lv.5)"
        }
      },
      {
        key = "AUG",
        name = "AUG",
        wid = 101006,
        ids = {
          1101006085,
          1101006075,
          1101006062,
          1101006033,
          1101006098,
          1101006106
        },
        names = {
          "Sin Rose-AUG (Lv.8)",
          "Army Breaker Roar-AUG (Lv.7)",
          "Oathbreaker Frost-AUG (Lv.8)",
          "Wandering Circus-AUG (Lv.5)",
          "Nine-Tails Fury - AUG (Lv.8) Red",
          "Nine-Tails Boost - AUG (Lv.8) Yellow"
        }
      },
      {
        key = "QBZ",
        name = "QBZ",
        wid = 101007,
        ids = {
          1101007071,
          1101007046,
          1101007078
        },
        names = {
          "Spirit Serpent Dance-QBZ (Lv.7)",
          "Radiant Spirit Maiden-QBZ (Lv.7)",
          "Icy Allure-QBZ (Lv.5)"
        }
      },
      {
        key = "M762",
        name = "M762",
        wid = 101008,
        ids = {
          1101008163,
          1101008154,
          1101008146,
          1101008136,
          1101008079,
          1101008061,
          1101008104,
          1101008126,
          1101008116,
          1101008051
        },
        names = {
          "Spirit Pavilion Shears-M762 (Lv.7)",
          "Platinum Skeleton-M762 (Lv.8)",
          "Pale Bone-M762 (Lv.8)",
          "Glaze Fairy-M762 (Lv.7)",
          "Eccentric Stranger-M762 (Lv.7)",
          "Precision Kill-M762 (Lv.7)",
          "Nebula Machine-M762 (Lv.8)",
          "Dragon Queen-M762 (Lv.7)",
          "Messi Legend-M762 (Lv.7)",
          "Romantic Melody-M762 (Lv.7)"
        }
      },
      {
        key = "Mk47",
        name = "Mk47",
        wid = 101009,
        ids = {1101009022, 1101009013},
        names = {
          "S28-MK47",
          "Chaos Chains-MK47"
        }
      },
      {
        key = "G36C",
        name = "G36C",
        wid = 101010,
        ids = {1101010029, 1101010024},
        names = {
          "Ancient Energy-G36C (Lv.5)",
          "Punk Pioneer-G36C"
        }
      },
      {
        key = "HoneyPot",
        name = "Honey Badger",
        wid = 101012,
        ids = {
          1101012018,
          1101012024,
          1101012009
        },
        names = {
          "Music Melody-Honey Badger (Lv.5)",
          "Manjiro-Honey Badger (Lv.5)",
          "Ultra Glow-Honey Badger (Lv.5)"
        }
      },
      {
        key = "FAMAS",
        name = "FAMAS",
        wid = 101100,
        ids = {1101100018},
        names = {
          "Cyber Phantom-FAMAS (Lv.5)"
        }
      },
      {
        key = "ACE32",
        name = "ACE32",
        wid = 101102,
        ids = {
          1101102049,
          1101102007,
          1101102017,
          1101102025
        },
        names = {
          "Dream Butterfly-ACE32 (Lv.8)",
          "Ultimate Collision-ACE32 (Lv.7)",
          "Divine Frost Thorn-ACE32 (Lv.7)",
          "Legendary Kraken-ACE32 (Lv.8)"
        }
      },
      {
        key = "UMP",
        name = "UMP",
        wid = 102002,
        ids = {
          1102002136,
          1102002424,
          1102002438,
          1102002446
        },
        names = {
          "Crystal Ice Spike-UMP45 (Lv.7)",
          "Soul Devour Gaze-UMP45 (Lv.7)",
          "Infernal Twins-UMP45 (Lv.8)",
          "Crimson Meteor Twins-UMP45 (Lv.8)"
        }
      },
      {
        key = "UZI",
        name = "UZI",
        wid = 102001,
        ids = {1102001120, 1102001130},
        names = {
          "Frost Crystal Hammer-UZI (Lv.8)",
          "Flame Shackles-UZI (Lv.7)"
        }
      },
      {
        key = "VECTOR",
        name = "VECTOR",
        wid = 102003,
        ids = {1102003080},
        names = {
          "Sky Piercer Wings-Vector (Lv.7)"
        }
      },
      {
        key = "THOMPSON",
        name = "THOMPSON",
        wid = 102004,
        ids = {1102004018, 1102004034},
        names = {
          "Candy Cannon-Thompson (Lv.5)",
          "Steam Clockwork-Thompson (Lv.5)"
        }
      },
      {
        key = "BIZON",
        name = "BIZON",
        wid = 102005,
        ids = {1102005072, 1102005078},
        names = {
          "Blazing Fang-PP-19 Bizon (Lv.5)",
          "PUBGM x Sakamoto Days PP-19 (Lv.5)"
        }
      },
      {
        key = "P90",
        name = "P90",
        wid = 102105,
        ids = {
          1102105028,
          1102105018,
          1102105012
        },
        names = {
          "Wind Rider-P90 (Lv.7)",
          "Golden Eagle-P90 (Lv.5)",
          "Cyber Cat-P90 (Lv.7)"
        }
      },
      {
        key = "K98",
        name = "Kar98K",
        wid = 103001,
        ids = {1103001179, 1103001191},
        names = {
          "Violet Volt-Kar98K (Lv.7)",
          "Scarlet Fireworks-Kar98K (Lv.7)"
        }
      },
      {
        key = "M24",
        name = "M24",
        wid = 103002,
        ids = {1103002087, 1103002059},
        names = {
          "Supreme Melody-M24 (Lv.7)",
          "Life Cycle-M24 (Lv.7)"
        }
      },
      {
        key = "AWM",
        name = "AWM",
        wid = 103003,
        ids = {
          1103003099,
          1103003087,
          1103003079,
          1103003062,
          1103003042
        },
        names = {
          "Chaos Calamity-AWM (Lv.7)",
          "White Serpent-AWM (Lv.7)",
          "Crimson Tide Dragon-AWM (Lv.7)",
          "Fatal Flame Phoenix-AWM (Lv.7)",
          "GODZILLA-AWM (Lv.7)"
        }
      },
      {
        key = "M1Garand",
        name = "M1 Garand",
        wid = 103103,
        ids = {1103103007},
        names = {
          "Warbreaker Will-M1 Garand (Lv.7)"
        }
      },
      {
        key = "AMR",
        name = "AMR",
        wid = 103012,
        ids = {
          1103012010,
          1103012019,
          1103012031
        },
        names = {
          "Bloodthirst Dragon-AMR (Lv.8)",
          "Holy Flame Lance-AMR (Lv.7)",
          "Spirit Spring Blade-AMR (Lv.7)"
        }
      },
      {
        key = "MK14",
        name = "MK14",
        wid = 103007,
        ids = {1103007038, 1103007043},
        names = {
          "Cute Dino-MK14 (Lv.5)",
          "Ribbon Gift-MK14 (Lv.5)"
        }
      },
      {
        key = "S12K",
        name = "S12K",
        wid = 104003,
        ids = {1104003037, 1104003046},
        names = {
          "Nuclear Rifle-S12K (Lv.5)",
          "Heartbeat Moment-S12K (Lv.5)"
        }
      },
      {
        key = "DBS",
        name = "DBS",
        wid = 104004,
        ids = {1104004035, 1104004051},
        names = {
          "Beast Armor-DBS (Lv.5)",
          "Takakura Ken-DBS (Lv.5)"
        }
      },
      {
        key = "M249",
        name = "M249",
        wid = 105001,
        ids = {1105001034, 1105001048},
        names = {
          "Party Cannon-M249 (Lv.7)",
          "Radiant Empress-M249 (Lv.7)"
        }
      },
      {
        key = "MG3",
        name = "MG3",
        wid = 105010,
        ids = {
          1105010008,
          1105010026,
          1105010028
        },
        names = {
          "Sky Dragon-MG3 (Lv.5)",
          "Shiro Mina-MG3 (Lv.5)",
          "Gorgeous Sky-MG3"
        }
      },
      {
        key = "Pan",
        name = "Pan",
        wid = 108004,
        ids = {
          1108004380,
          1108004416,
          1108004283,
          1108004230,
          1108004020,
          1108004001,
          1108004027,
          1108004009,
          1108004017,
          1108004018,
          1108004021,
          1108004026,
          1108004031,
          1108004033,
          1108004034
        },
        names = {
          "Crimson Lotus Godzilla-Pan",
          "Flame Dance Folding Fan-Pan (Lv.3)",
          "Prestige Bulwark-Pan (Lv.6)",
          "Sally-Pan",
          "BAPE-Pan",
          "Flame Pizza-Pan",
          "Frost Crystal Core-Pan",
          "Target Practice-Pan",
          "War Queen-Pan",
          "War King-Pan",
          "Halloween Surprise-Pan",
          "Grizzly Roar-Pan",
          "Sexy Panda-Pan",
          "Frost Charm-Pan",
          "Yellow-Pan"
        }
      }
    }
    _G.SkinZoneSuits = {
      {
        id = 1408045,
        name = "Frost Druvaen X-Suit (7-Star)"
      },
      {
        id = 1407995,
        name = "New Arrival Set"
      },
      {
        id = 1407921,
        name = "Demon Heart Cupid Set"
      },
      {
        id = 1408078,
        name = "Platinum Soulmeister Set"
      },
      {id = 1407917, name = "Pollux Set"},
      {id = 1407916, name = "Castor Set"},
      {
        id = 1407906,
        name = "Chaos Deity Set"
      },
      {
        id = 1406432,
        name = "Phoenix Adarna Set "
      },
      {
        id = 1406388,
        name = "Evangelion Mari Plugsuit"
      },
      {
        id = 1407894,
        name = "Dual Realm Detective Set"
      },
      {
        id = 1407870,
        name = "Dimension Diva Set"
      },
      {
        id = 1407856,
        name = "Blazing Feather Finissa Ultimate (7-Star)"
      },
      {
        id = 1407812,
        name = "Spirit Immortal Lord Set"
      },
      {
        id = 1407811,
        name = "Godchild of Seasons Set"
      },
      {
        id = 1407758,
        name = "Ice Soul Goddess Set"
      },
      {
        id = 1407757,
        name = "Frost Core Phantom Set"
      },
      {
        id = 1407727,
        name = "Soulbound Master Set"
      },
      {
        id = 1407188,
        name = "Gon Character Set"
      },
      {
        id = 1408068,
        name = "Dungeon Bandit Set"
      },
      {
        id = 1405121,
        name = "Infected Patient Set"
      },
      {
        id = 1405341,
        name = "Devil Wings Set"
      },
      {
        id = 1405340,
        name = "Angel Wings Set"
      },
      {
        id = 1407726,
        name = "Butterfly Dream Hermit Set"
      },
      {
        id = 1407695,
        name = "Phantom Banquet Set"
      },
      {
        id = 1407668,
        name = "Sin Queen Set"
      },
      {
        id = 1407667,
        name = "Banner Zuweier Ultimate (7-Star)"
      },
      {
        id = 1407631,
        name = "Starship Admiral Set"
      },
      {
        id = 1407618,
        name = "Polar Hades Set"
      },
      {
        id = 1407573,
        name = "Neon Phantom Wings Set"
      },
      {
        id = 1407572,
        name = "Blood Prison Hunter Set"
      },
      {
        id = 1407559,
        name = "Dark Moon Supreme Set"
      },
      {
        id = 1405116,
        name = "Umbrella Costume A"
      },
      {
        id = 1407550,
        name = "Golden Empress Ultimate (7-Star)"
      },
      {
        id = 1407523,
        name = "Defiant Emperor Set"
      },
      {
        id = 1407522,
        name = "Quicksand Princess Set"
      },
      {
        id = 1407512,
        name = "Nether Anubis Ultimate (7-Star)"
      },
      {
        id = 1407471,
        name = "Frost Sword Maiden Set"
      },
      {
        id = 1407470,
        name = "Wandering Immortal Set"
      },
      {
        id = 1407459,
        name = "Sugar Snowman Set"
      },
      {
        id = 1405069,
        name = "Ada Costume"
      },
      {
        id = 1407425,
        name = "Night Reaper Set"
      },
      {
        id = 1406386,
        name = "Evangelion Rei Plugsuit"
      },
      {
        id = 1407391,
        name = "Lady Rose Set"
      },
      {
        id = 1407366,
        name = "Wind Spirit Gal Ultimate (7-Star)"
      },
      {
        id = 1407330,
        name = "Pale Admiral Set"
      },
      {
        id = 1407329,
        name = "Neon Diva Set"
      },
      {
        id = 1407286,
        name = "Cyber Cat Set"
      },
      {
        id = 1407285,
        name = "Mercury Valkyrie Set"
      },
      {
        id = 1407277,
        name = "Flame Ancient God Set"
      },
      {
        id = 1407276,
        name = "Divine Feather Lover Set"
      },
      {
        id = 1407275,
        name = "Ember Angel Set"
      },
      {
        id = 1407225,
        name = "Glaze Fairy Set"
      },
      {
        id = 1407224,
        name = "Divine Golden Emperor Set"
      },
      {
        id = 1407219,
        name = "Holy Flame Igni Ultimate (7-Star)"
      },
      {
        id = 1407161,
        name = "White Serpent Set"
      }
    }
    _G.SkinZoneHelmets = {
      {
        id = 1502001014,
        name = "Hell Knight Helmet"
      },
      {
        id = 1502001439,
        name = "Auric Reign Helmet"
      },
      {
        id = 1502001031,
        name = "Mutated Helmet"
      },
      {
        id = 1502001003,
        name = "Cyan Cyberpunk Helmet"
      },
      {
        id = 1502001004,
        name = "Purple Cyberpunk Helmet"
      },
      {
        id = 1502001005,
        name = "Green Slayer Helmet"
      },
      {
        id = 1502001006,
        name = "Blood Tide Helmet"
      },
      {
        id = 1502001008,
        name = "Brave Chicken Helmet"
      },
      {
        id = 1502001009,
        name = "Rock Star Helmet"
      },
      {
        id = 1502001012,
        name = "Galaxy Guard Helmet"
      },
      {
        id = 1502001013,
        name = "Champion Chicken Helmet"
      },
      {
        id = 1502001015,
        name = "Sunflower Helmet"
      },
      {
        id = 1502001016,
        name = "Sabertooth Helmet"
      },
      {
        id = 1502001017,
        name = "Emergency Rescue Helmet"
      },
      {
        id = 1502001018,
        name = "Roaring Jack Helmet"
      },
      {
        id = 1502001019,
        name = "Sky Knight Helmet"
      },
      {
        id = 1502001020,
        name = "Laughing Jack Helmet"
      },
      {
        id = 1502001021,
        name = "Wolf Heart Helmet"
      },
      {
        id = 1502001022,
        name = "Searing Lava Helmet"
      },
      {
        id = 1502001023,
        name = "Ice Crystal Core Helmet"
      },
      {
        id = 1502001025,
        name = "Snowfield Guardian Helmet"
      },
      {
        id = 1502001026,
        name = "War Yeti Helmet"
      },
      {
        id = 1502001027,
        name = "Sexy Panda Helmet"
      },
      {
        id = 1502001028,
        name = "Scarlet Beast Helmet"
      },
      {
        id = 1502001029,
        name = "Golden Ivory Helmet"
      },
      {
        id = 1502001030,
        name = "Christmas Surprise Helmet"
      },
      {
        id = 1502001031,
        name = "Fright Mutation Helmet"
      },
      {
        id = 1502001032,
        name = "Scarlet Touch Helmet"
      },
      {
        id = 1502001033,
        name = "Star Sea Roamer Helmet"
      },
      {
        id = 1502001034,
        name = "Ultimate Charm Helmet"
      },
      {
        id = 1502001035,
        name = "Radiation Frogman Helmet"
      },
      {
        id = 1502001036,
        name = "Romantic Angel Helmet"
      }
    }
    _G.SkinZoneBags = {
      {
        id = 1501001024,
        name = "Bat Count Backpack"
      },
      {
        id = 1501001726,
        name = "Wrath of Retribution Backpack"
      },
      {
        id = 1501001707,
        name = "Prison Realm Backpack"
      },
      {
        id = 1501001672,
        name = "Stellarwing Flutter Backpack"
      },
      {
        id = 1501001738,
        name = "Ferrari Backpack"
      },
      {
        id = 1501001668,
        name = "Corrupted Crown Backpack"
      },
      {
        id = 1501001741,
        name = "Sanctuary Traveler Backpack"
      },
      {
        id = 1501001277,
        name = "Godzilla Backpack"
      },
      {
        id = 1501001008,
        name = "Red and Black Backpack"
      },
      {
        id = 1501001009,
        name = "Azure Storm Backpack"
      },
      {
        id = 1501001011,
        name = "Brave Chicken Backpack"
      },
      {
        id = 1501001057,
        name = "Ryan Backpack"
      },
      {
        id = 1501001013,
        name = "Pink Girl Backpack"
      },
      {
        id = 1501001014,
        name = "Street Kid Backpack"
      },
      {
        id = 1501001015,
        name = "Little Flying Bear Backpack"
      },
      {
        id = 1501001016,
        name = "Emergency Rescue Backpack"
      },
      {
        id = 1501001017,
        name = "Shadow Warrior Backpack"
      },
      {
        id = 1501001018,
        name = "Time-Space Wanderer Backpack"
      },
      {
        id = 1501001019,
        name = "Hiking Traveler Backpack"
      },
      {
        id = 1501001020,
        name = "Gorgeous Mountains Backpack"
      },
      {
        id = 1501001021,
        name = "Steel Shadow Backpack"
      },
      {
        id = 1501001022,
        name = "Halloween Imp Backpack"
      },
      {
        id = 1501001023,
        name = "Mischief Night Backpack"
      },
      {
        id = 1501001025,
        name = "Thanksgiving Feast Backpack"
      },
      {
        id = 1501001026,
        name = "Silly Chick Backpack"
      },
      {
        id = 1501001027,
        name = "Dragon Hunter Backpack"
      },
      {
        id = 1501001028,
        name = "Wasteland Overlord Backpack"
      },
      {
        id = 1501001029,
        name = "Hiker Backpack"
      },
      {
        id = 1501001030,
        name = "Nutcracker Backpack"
      },
      {
        id = 1501001031,
        name = "War Yeti Backpack"
      },
      {
        id = 1501001032,
        name = "Sexy Panda Backpack"
      },
      {
        id = 1501001033,
        name = "Field Shadow Backpack"
      }
    }
    _G.SkinZoneGrenades = {
      {
        id = 612004238,
        name = "Spiral Shuriken Grenade"
      },
      {
        id = 612004001,
        name = "Ice Witch Grenade"
      },
      {
        id = 612004002,
        name = "Thanksgiving Grenade Skin"
      },
      {
        id = 612004003,
        name = "Surprise Melon Grenade"
      },
      {
        id = 612004004,
        name = "Surprise Night Grenade"
      },
      {
        id = 612004007,
        name = "Dream Dawn Grenade"
      },
      {
        id = 612004011,
        name = "Sleepless City Grenade"
      },
      {
        id = 612004016,
        name = "Searing Maniac Grenade"
      },
      {
        id = 612004017,
        name = "Scarlet Hell Grenade"
      },
      {
        id = 612004023,
        name = "Angry Chick Grenade"
      },
      {
        id = 612004024,
        name = "Temple Agents Grenade"
      },
      {
        id = 612004025,
        name = "Golden Lantern Grenade"
      },
      {
        id = 612004026,
        name = "Scarlet Night Grenade"
      },
      {
        id = 612004027,
        name = "Rainbow Note Grenade"
      },
      {
        id = 612004029,
        name = "Mr. Woof Grenade"
      },
      {
        id = 612004035,
        name = "83 Cricket Grenade"
      },
      {
        id = 612004036,
        name = "Cute Kitty Grenade"
      },
      {
        id = 612004039,
        name = "Mystic Night Grenade"
      },
      {
        id = 612004040,
        name = "Candy Knight Grenade"
      },
      {
        id = 612004041,
        name = "Lost Girl Grenade"
      },
      {
        id = 612004043,
        name = "Pharaoh Gem Pouch Grenade"
      },
      {
        id = 612004044,
        name = "Puppet Prince Grenade"
      },
      {
        id = 612004045,
        name = "Bad Boy Grenade"
      },
      {
        id = 612004047,
        name = "Thorn Guard Grenade"
      },
      {
        id = 612004049,
        name = "Justice Bringer Grenade"
      },
      {
        id = 612004050,
        name = "Emoji Lover Grenade"
      },
      {
        id = 612004051,
        name = "Sharp Moon Blade Grenade"
      },
      {
        id = 612004055,
        name = "Danger Zone Grenade"
      },
      {
        id = 612004056,
        name = "Cat Furball Grenade"
      },
      {
        id = 612004058,
        name = "Colorful Pinecone Grenade"
      },
      {
        id = 612004060,
        name = "Bug Exterminator Grenade"
      },
      {
        id = 612004063,
        name = "Pearl Gold Pot Grenade"
      },
      {
        id = 612004064,
        name = "Gorgeous Purple Night Grenade"
      },
      {
        id = 612004066,
        name = "Golden Queen Bee Grenade"
      },
      {
        id = 612004067,
        name = "Little Octopus Grenade"
      },
      {
        id = 612004068,
        name = "Nebula Blast Grenade"
      },
      {
        id = 612004069,
        name = "Infinite Loop Grenade"
      },
      {
        id = 612004070,
        name = "Deep Sea Hunter Grenade"
      },
      {
        id = 612004071,
        name = "Glacier King Grenade"
      },
      {
        id = 612004072,
        name = "Exploding Sheep Grenade"
      },
      {
        id = 612004073,
        name = "Mecha Core Grenade"
      },
      {
        id = 612004074,
        name = "Milk Box Grenade"
      },
      {
        id = 612004075,
        name = "BUG Grenade"
      },
      {
        id = 612004078,
        name = "Wild Wasteland Grenade"
      },
      {
        id = 612004080,
        name = "Deadly Cabbage Grenade"
      },
      {
        id = 612004081,
        name = "Lucky Fruit Grenade"
      },
      {
        id = 612004084,
        name = "Treasure Candelabra Grenade"
      },
      {
        id = 612004087,
        name = "Dream Butterfly Grenade"
      },
      {
        id = 612004089,
        name = "Jinx Fury Grenade"
      },
      {
        id = 612004091,
        name = "Mystic Power Grenade"
      },
      {
        id = 612004092,
        name = "Blooming Flowers Grenade"
      },
      {
        id = 612004093,
        name = "Amber Box Grenade"
      },
      {
        id = 612004094,
        name = "Ocean Lord Grenade"
      },
      {
        id = 612004095,
        name = "Tiger Samurai Grenade"
      },
      {
        id = 612004096,
        name = "Tomato Bomb Grenade"
      },
      {
        id = 612004097,
        name = "Silent Kill Grenade"
      },
      {
        id = 612004099,
        name = "Bonsai Girl Grenade"
      },
      {
        id = 612004100,
        name = "Nebula Stun Grenade"
      },
      {
        id = 612004101,
        name = "Battlegrounds Explorer Grenade"
      },
      {
        id = 612004102,
        name = "Dr. Bear Grenade"
      },
      {
        id = 612004103,
        name = "First Love Set - Grenade"
      },
      {
        id = 612004105,
        name = "Green Era Stun Grenade"
      },
      {
        id = 612004108,
        name = "Miracle Shape Grenade"
      },
      {
        id = 612004111,
        name = "Sweetheart Stun Grenade"
      },
      {
        id = 612004112,
        name = "EVANGELION 8th Angel Grenade"
      },
      {
        id = 612004115,
        name = "Icy Lemon Grenade"
      },
      {
        id = 612004116,
        name = "Butcher Grenade"
      },
      {
        id = 612004120,
        name = "Thorn Crown Grenade"
      },
      {
        id = 612004121,
        name = "Night City Samurai Grenade"
      },
      {
        id = 612004124,
        name = "Bright Galaxy Grenade"
      },
      {
        id = 612004132,
        name = "Golden Blood Amber Grenade"
      },
      {
        id = 612004134,
        name = "Golden Glaze Grenade"
      },
      {
        id = 612004135,
        name = "Red Cloud Golden Dragon Grenade"
      },
      {
        id = 612004136,
        name = "Messi Legend Grenade"
      },
      {
        id = 612004140,
        name = "Jade Rabbit Fairy Grenade"
      },
      {
        id = 612004143,
        name = "Bruce Lee Dragon Roar Grenade"
      },
      {
        id = 612004148,
        name = "Demon Flame Furnace Grenade"
      },
      {
        id = 612004150,
        name = "Tasty Temptation Grenade"
      },
      {
        id = 612004153,
        name = "Supreme Melody Grenade"
      },
      {
        id = 612004155,
        name = "Wonderful Ball Grenade"
      },
      {
        id = 612004156,
        name = "Violet Volt Grenade"
      },
      {
        id = 612004157,
        name = "Fool Embrace Grenade"
      },
      {
        id = 612004158,
        name = "Decisive Day Grenade"
      },
      {
        id = 612004159,
        name = "Cute Girl Grenade"
      },
      {
        id = 612004160,
        name = "Igloo Snow Blast Grenade"
      },
      {
        id = 612004161,
        name = "Rainbow Leopard Girl Stun Grenade"
      },
      {
        id = 612004162,
        name = "Snack Box Stun Grenade"
      },
      {id = 612004163, name = "RS Dhamaka"},
      {
        id = 612004164,
        name = "Mecha Soul Shinobi Grenade"
      },
      {
        id = 612004165,
        name = "Dragon Roar Realm Grenade"
      },
      {
        id = 612004166,
        name = "White Serpent Grenade"
      },
      {
        id = 612004167,
        name = "Cricket Grenade"
      },
      {
        id = 612004168,
        name = "Holy Flame Lance Grenade"
      },
      {
        id = 612004169,
        name = "Divine Golden Emperor Grenade"
      },
      {
        id = 612004170,
        name = "Glaze Fairy Grenade"
      },
      {
        id = 612004171,
        name = "Deadly Potion Grenade"
      },
      {
        id = 612004172,
        name = "Melody Cat Girl Grenade"
      },
      {
        id = 612004173,
        name = "Light Dark Temple Grenade"
      },
      {
        id = 612004174,
        name = "Sealed Nether Grenade"
      },
      {
        id = 612004175,
        name = "Fatal Foil Grenade"
      },
      {
        id = 612004176,
        name = "Cyber Cat Grenade"
      },
      {
        id = 612004177,
        name = "Wind Halberd Grenade"
      },
      {
        id = 612004178,
        name = "Neon Diva Grenade"
      },
      {
        id = 612004179,
        name = "Legendary Kraken Grenade"
      },
      {
        id = 612004180,
        name = "Bad Hermit Crab Grenade"
      },
      {
        id = 612004181,
        name = "Phantom Bunny Girl Grenade"
      },
      {
        id = 612004182,
        name = "Pale Bone Grenade"
      },
      {
        id = 612004183,
        name = "Scarlet Fireworks Grenade"
      },
      {
        id = 612004184,
        name = "Army Breaker Roar Grenade"
      },
      {
        id = 612004185,
        name = "Silver Violet Valkyrie Grenade"
      },
      {
        id = 612004186,
        name = "Night Judgment Grenade"
      },
      {
        id = 612004187,
        name = "Frost War God Grenade"
      },
      {
        id = 612004188,
        name = "Sugar Snowman Grenade"
      },
      {
        id = 612004189,
        name = "Cold Iron Freeze Grenade"
      },
      {
        id = 612004190,
        name = "Lucky Pouch Grenade"
      },
      {
        id = 612004191,
        name = "Spirit Serpent Dance Grenade"
      },
      {
        id = 612004192,
        name = "Tiger Roar Ink Grenade"
      },
      {
        id = 612004193,
        name = "Spirit Spring Blade Grenade"
      },
      {
        id = 612004194,
        name = "Blue Shadow Assault Grenade"
      },
      {
        id = 612004195,
        name = "Soul Devour Gaze Grenade"
      },
      {
        id = 612004196,
        name = "Crimson Lotus Stun Grenade"
      },
      {
        id = 612004197,
        name = "Sand Shadow Kingdom Grenade"
      },
      {
        id = 612004198,
        name = "Defiant Emperor Grenade"
      },
      {
        id = 612004199,
        name = "Evil Bunny Girl Grenade"
      },
      {
        id = 612004200,
        name = "Mecha Valkyrie Grenade"
      },
      {
        id = 612004201,
        name = "Sun Moon Glory Grenade"
      },
      {
        id = 612004202,
        name = "Blood Prison Parasite Grenade"
      },
      {
        id = 612004203,
        name = "Neon Phantom Wings Grenade"
      },
      {
        id = 612004204,
        name = "Flame Shackles Grenade"
      },
      {
        id = 612004205,
        name = "Crimson Tide Dragon Grenade"
      },
      {
        id = 612004206,
        name = "Wild Ops Grenade"
      },
      {
        id = 612004207,
        name = "Star Destroyer Grenade"
      },
      {
        id = 612004208,
        name = "Sin Rose Grenade"
      },
      {
        id = 612004209,
        name = "Pink Star Grenade"
      },
      {
        id = 612004210,
        name = "2025 Esports Grenade"
      },
      {
        id = 612004211,
        name = "Naughty Demon Grenade"
      },
      {
        id = 612004212,
        name = "Night Butterfly Kiss Grenade"
      },
      {
        id = 612004213,
        name = "Spirit Pavilion Shears Grenade"
      },
      {
        id = 612004214,
        name = "Soul Contract Grenade"
      },
      {
        id = 612004215,
        name = "Claw Burst Grenade"
      },
      {
        id = 612004216,
        name = "Celebration Stun Grenade"
      },
      {
        id = 612004217,
        name = "Speed Impact Grenade"
      },
      {
        id = 612004218,
        name = "Ice Sickle Grenade"
      },
      {
        id = 612004219,
        name = "Ice Soul Phantom Feather Grenade"
      },
      {
        id = 612004220,
        name = "Tundra Tribe Grenade"
      },
      {
        id = 612004221,
        name = "Demon Mask Ninja Grenade"
      },
      {
        id = 612004222,
        name = "Wind Rider Grenade"
      },
      {
        id = 612004223,
        name = "Sacred Tree Grenade"
      },
      {
        id = 612004224,
        name = "Crimson Sky Sword Grenade"
      },
      {
        id = 612004225,
        name = "Phoenix Radiance Grenade"
      },
      {
        id = 612004226,
        name = "Blood Raven Heart Grenade"
      },
      {
        id = 612004227,
        name = "Rhythm Light Grenade"
      },
      {
        id = 612004228,
        name = "Brilliant Fireworks Grenade"
      },
      {
        id = 612004229,
        name = "Colorful Era Grenade"
      },
      {
        id = 612004230,
        name = "Yellow Army Burst"
      },
      {
        id = 612004231,
        name = "Neon Phantom Grenade"
      },
      {
        id = 612004232,
        name = "Chaos Calamity Grenade"
      },
      {
        id = 612004233,
        name = "Infernal Twins Grenade"
      },
      {
        id = 612004234,
        name = "Warbreaker Will Grenade"
      },
      {
        id = 612004235,
        name = "Sweet Prison Grenade"
      }
    }
    _G.SkinZoneVehicles = {
      {
        key = "DACIA",
        name = "Sedan / Dacia",
        vid = 1903,
        ids = {
          1903220,
          1903221,
          1903222,
          1903223,
          1903218,
          1903219,
          1903212,
          1903213,
          1903074,
          1903075,
          1903076,
          1903230
        },
        names = {
          "Apollo Intensa Emozione (Magma Flow)",
          "Apollo Intensa Emozione (Phantom Violet)",
          "Apollo Intensa Emozione (Clash Duel)",
          "Apollo Intensa Emozione (Eye of the Storm)",
          "Porsche Panamera Turbo S (Sapphire Blue)",
          "Porsche Panamera Turbo S (Viper Green)",
          "Wasp Sting Sedan",
          "Swift Wasp Sedan",
          "Koenigsegg Gemera (Silver Gray)",
          "Koenigsegg Gemera (Rainbow Shadow)",
          "Koenigsegg Gemera (Dawn Light)",
          "Ferrari ROMA (Racing Red)"
        }
      },
      {
        key = "COUPERB",
        name = "Sports Car / Coupe RB",
        vid = 1961,
        ids = {
          1961065,
          1961070,
          1961067,
          1961062,
          1961063,
          1961144,
          1961151,
          1961152,
          1961153,
          1961147,
          1961148,
          1961149
        },
        names = {
          "Apollo EVO (Gilded Gold)",
          "Ferrari LaFerrari (Crimson Nebula)",
          "Apollo EVO (Snow Blade)",
          "Porsche 918 Spyder (Water Ripple)",
          "Porsche 918 Spyder (Aurora Silver)",
          "Lamborghini Invencible Rosso Efesto",
          "Bugatti Bolide Mirror Blade",
          "Bugatti Bolide Spider Lily",
          "Bugatti Bolide Frozen Lake Phantom",
          "McLaren P1 Starry Sky",
          "McLaren P1 Dream Pink",
          "McLaren P1 Volcano Yellow"
        }
      },
      {
        key = "BUGGY",
        name = "Off-Road / Buggy",
        vid = 1907,
        ids = {
          1907054,
          1907058,
          1907010,
          1907011,
          1907012,
          1907013,
          1907014,
          1907016,
          1907018,
          1907022,
          1907023,
          1907027
        },
        names = {
          "McLaren Formula 1 Team Race Car (Digital)",
          "McLaren Formula 1 Team Race Car",
          "Bowknot Buggy",
          "Emergency Rescue Buggy",
          "Searing Lava Buggy",
          "Christmas Charm Buggy",
          "Crazy Offroad Buggy",
          "Graffiti Space Buggy",
          "Scarlet Hell Buggy",
          "Flying Witch Buggy",
          "Faded Glory Buggy",
          "Black Lizard Buggy"
        }
      },
      {
        key = "UAZ",
        name = "Jeep / UAZ",
        vid = 1908,
        ids = {
          1908117,
          1908118,
          1908119
        },
        names = {
          "Ferrari Purosangue (Rising Flame)",
          "Ferrari Purosangue (Racing Red)",
          "Ferrari Purosangue (Modena Yellow)"
        }
      },
      {
        key = "MOTO",
        name = "Motorcycle",
        vid = 1901,
        ids = {
          1901076,
          1901090,
          1901005,
          1901006,
          1901007,
          1901009,
          1901011,
          1901012,
          1901013,
          1901014,
          1901015,
          1901018
        },
        names = {
          "Ducati Panigale V4S Swift Mirage",
          "Night Ember 2-Seat Motorcycle",
          "Purple Cyberpunk Motorcycle",
          "Speed Racer Motorcycle",
          "Time-Space Wanderer Motorcycle",
          "Crimson Count Motorcycle",
          "Speed Lemon Motorcycle",
          "Nutcracker Motorcycle",
          "Ice Dragon Roar Motorcycle",
          "Ice Charm Motorcycle",
          "Scarlet Beast Motorcycle",
          "Skeleton Chariot (Lv.3)"
        }
      },
      {
        key = "SIDECARMOTO",
        name = "Sidecar Motorcycle",
        vid = 1902,
        ids = {
          1902010,
          1902011,
          1902017,
          1902018,
          1902019,
          1902020,
          1902022,
          1902023,
          1902024,
          1902025,
          1902026,
          1902030
        },
        names = {
          "Joker Fool Sidecar Motorcycle",
          "Poker Rider Sidecar Motorcycle",
          "Mystic Phantom Sidecar Motorcycle",
          "Pearl Throne Sidecar Motorcycle",
          "Colorful Festival Sidecar Motorcycle",
          "Mecha Shark Sidecar Motorcycle",
          "Sassy Bunny Sidecar Motorcycle",
          "Baby Shark & William Motorcycle",
          "Raccoon Mansion Sidecar Motorcycle",
          "Rainbow Leopard Girl Sidecar Motorcycle",
          "Snow Bear Assault Sidecar Motorcycle",
          "Dream Fairytale Sidecar Motorcycle (Lv.4)"
        }
      },
      {
        key = "BLOOMSC",
        name = "Scooter",
        vid = 1917,
        ids = {1917005, 1917006},
        names = {
          "Ancient City Night Scooter",
          "Dream Bloom Scooter"
        }
      },
      {
        key = "RONY",
        name = "Rony Pickup",
        vid = 1916,
        ids = {
          1916004,
          1916005,
          1916006
        },
        names = {
          "Tesla Cybertruck (Laser Silver)",
          "Tesla Cybertruck (Wasteland Blue)",
          "Tesla Cybertruck (Polar Black)"
        }
      },
      {
        key = "RZR",
        name = "RZR",
        vid = 1966,
        ids = {
          1966016,
          1966017,
          1966018
        },
        names = {
          "Polaris RZR Turbo R 4",
          "Polaris RZR Pro R 4",
          "Skeleton Trail RZR"
        }
      },
      {
        key = "BIGFOOT",
        name = "Bigfoot",
        vid = 1953,
        ids = {
          1953008,
          1953009,
          1953010,
          1953016,
          1953018,
          1953021
        },
        names = {
          "Angry Kraken Bigfoot (Lv.4)",
          "Frieren Monster Truck",
          "Sky Dominion Monster Truck",
          "Starlight Stream Bigfoot (Lv.4)",
          "Painted Walker Monster Truck",
          "Gamabunta Monster Truck"
        }
      },
      {
        key = "HORSE",
        name = "Horse",
        vid = 1987,
        ids = {
          1987002,
          1987003,
          1987004
        },
        names = {
          "Purple Flame Steed",
          "Survey Corps Horse",
          "Golden Pegasus"
        }
      },
      {
        key = "MINIBUS",
        name = "Minibus",
        vid = 1904,
        ids = {
          1904004,
          1904005,
          1904007,
          1904008,
          1904009,
          1904010,
          1904011,
          1904012,
          1904015,
          1904016,
          1904017,
          1904018
        },
        names = {
          "Tactical JK Bus",
          "Brave Chicken Bus",
          "Tsunami Bus",
          "Wrestling Champion Bus",
          "Cool Battle Chicken Bus",
          "Grizzly Roar Bus",
          "Dream Ice Cream Bus",
          "Field Champion Bus",
          "Ancient City Night Bus",
          "PUBGM x NewJeans Minibus",
          "Broken Doll Bus",
          "Frieren Minibus"
        }
      },
      {
        key = "BOAT",
        name = "Boat",
        vid = 1911,
        ids = {
          1911006,
          1911013,
          1911014,
          1911015,
          1911019,
          1911020
        },
        names = {
          "Raging Waves Speedboat",
          "Royal Gold Pattern Speedboat",
          "Purple Night Cruise Speedboat",
          "Ice Sea Cruise Speedboat",
          "Divine Golden Guard Speedboat (Lv.4)",
          "Sonic Speedboat"
        }
      },
      {
        key = "ROADSTER",
        name = "Roadster",
        vid = 19116,
        ids = {
          1915021,
          1915022,
          1915017,
          1915018,
          1915005,
          1915006,
          1915007,
          1915008,
          1915009,
          19116002,
          19116003,
          19116004
        },
        names = {
          "Porsche 911 Carrera 4 GTS Cabriolet (Starlight Purple)",
          "Porsche 911 Carrera 4 GTS Cabriolet (Starlight Ruby)",
          "Heavenly Punishment Convertible",
          "Abyss Arbiter Convertible",
          "Aston Martin DBS Volante Star Galaxy",
          "Aston Martin DBS Volante Fantasy Pink Diamond",
          "Aston Martin DBS Volante Polar Night Bronze",
          "Bentley Continental GT Convertible Mulliner (Lucent Dream)",
          "Bentley Continental GT Convertible Mulliner (Purple Noble)",
          "Ferrari SF90 XX Spider (Racing Red)",
          "Ferrari SF90 XX Spider (Frost Moon Glow)",
          "Ferrari SF90 XX Spider (Racing Geek)"
        }
      },
      {
        key = "MIRADO",
        name = "Mirado / Mirado",
        vid = 1914,
        ids = {
          1915021,
          1915022,
          1915017,
          1915018,
          1915005,
          1915006,
          1915007,
          1915008,
          1915009
        },
        names = {
          "Porsche 911 Carrera 4 GTS Cabriolet (Starlight Purple)",
          "Porsche 911 Carrera 4 GTS Cabriolet (Starlight Ruby)",
          "Heavenly Punishment Convertible",
          "Abyss Arbiter Convertible",
          "Aston Martin DBS Volante Star Galaxy",
          "Aston Martin DBS Volante Fantasy Pink Diamond",
          "Aston Martin DBS Volante Polar Night Bronze",
          "Bentley Continental GT Convertible Mulliner (Lucent Dream)",
          "Bentley Continental GT Convertible Mulliner (Purple Noble)"
        }
      },
      {
        key = "MIRADOC",
        name = "Mirado Convertible",
        vid = 1915,
        ids = {
          1915021,
          1915022,
          1915017,
          1915018,
          1915005,
          1915006,
          1915007,
          1915008,
          1915009
        },
        names = {
          "Porsche 911 Carrera 4 GTS Cabriolet (Starlight Purple)",
          "Porsche 911 Carrera 4 GTS Cabriolet (Starlight Ruby)",
          "Heavenly Punishment Convertible",
          "Abyss Arbiter Convertible",
          "Aston Martin DBS Volante Star Galaxy",
          "Aston Martin DBS Volante Fantasy Pink Diamond",
          "Aston Martin DBS Volante Polar Night Bronze",
          "Bentley Continental GT Convertible Mulliner (Lucent Dream)",
          "Bentley Continental GT Convertible Mulliner (Purple Noble)"
        }
      }
    }
    _G.SkinZoneTrails = {
      {
        id = 4531001,
        name = "Star Painted Violet Trail"
      },
      {
        id = 4531002,
        name = "Golden Leaf Glow Trail"
      },
      {
        id = 4531003,
        name = "Bubble Summer Trail"
      },
      {
        id = 4531004,
        name = "Moon Birch Spirit Trail"
      },
      {
        id = 4541001,
        name = "Cool Graffiti Footprints"
      },
      {
        id = 4541004,
        name = "Azure Ripples Footprints"
      },
      {
        id = 4541005,
        name = "Moonfall Mark Footprints"
      }
    }
    _G.SkinZoneGloves = {
      {
        id = 452001,
        name = "Frost Gloves"
      },
      {
        id = 452002,
        name = "Ink Wash Gloves"
      },
      {
        id = 452003,
        name = "Quicksand Gloves"
      },
      {
        id = 452004,
        name = "Web-Shooter Gloves"
      },
      {
        id = 452105,
        name = "Web-Swing Gloves"
      }
    }
    _G.PetSkinMap = {
      50000,
      50001,
      50002,
      50003,
      50004,
      50005,
      50006,
      50007,
      50008,
      50009,
      50010,
      50011,
      50012,
      50013,
      50014,
      50015,
      50016,
      50017,
      50018,
      50019,
      50020,
      50021,
      50022,
      50023,
      50024,
      50025,
      50026,
      50027,
      50028,
      50029,
      50030,
      50031,
      50032,
      50033,
      50034,
      50035,
      50036,
      50037,
      50038,
      50039,
      50040,
      50041,
      50042,
      50043,
      50044,
      50045,
      50046,
      50047
    }
    _G.PetSkinMapIndex = _G.PetSkinMapIndex or 1
    _G.SkinZonePets = {
      {id = 50000, name = "Ray Ray"},
      {id = 50001, name = "Falcon"},
      {id = 50002, name = "Blackback"},
      {
        id = 50003,
        name = "Godzilla Companion"
      },
      {
        id = 50004,
        name = "Kong Companion"
      },
      {id = 50005, name = "Poro"},
      {
        id = 50006,
        name = "Cassie Companion"
      },
      {
        id = 50007,
        name = "Tel Reg Companion"
      },
      {id = 50008, name = "Kitty"},
      {id = 50009, name = "Shiba Pup"},
      {
        id = 50010,
        name = "Pianpian Companion"
      },
      {id = 50011, name = "Teddy Bear"},
      {
        id = 50012,
        name = "Robin Hood Teddy"
      },
      {
        id = 50013,
        name = "Sherlock Teddy"
      },
      {
        id = 50014,
        name = "Immortal Cat Spirit"
      },
      {
        id = 50015,
        name = "Count Pumpkin Companion"
      },
      {
        id = 50016,
        name = "Mischief Imp Companion"
      },
      {
        id = 50017,
        name = "Swift Frost Wolf"
      },
      {
        id = 50018,
        name = "Disciple Panda"
      },
      {
        id = 50019,
        name = "Drunken Panda"
      },
      {
        id = 50020,
        name = "Fighter Panda"
      },
      {
        id = 50021,
        name = "Lv.3 Helmet BE@BAN"
      },
      {
        id = 50022,
        name = "Ghillie BE@BAN"
      },
      {
        id = 50023,
        name = "Lucky Airdrop BE@BAN"
      },
      {
        id = 50024,
        name = "Underworld Traveler BE@BAN"
      },
      {
        id = 50025,
        name = "Roaming Raptor"
      },
      {
        id = 50026,
        name = "Bone Dragon Baby"
      },
      {id = 50027, name = "Lord Karin"},
      {
        id = 50028,
        name = "Adult Pilaf"
      },
      {
        id = 50029,
        name = "Young Pilaf"
      },
      {
        id = 50030,
        name = "Ghost Boo Companion"
      },
      {
        id = 50031,
        name = "Naughty Snowy Companion"
      },
      {
        id = 50032,
        name = "LINE FRIENDS Sally"
      },
      {
        id = 50033,
        name = "Lion Companion"
      },
      {
        id = 50034,
        name = "Cheetah Companion"
      },
      {
        id = 50035,
        name = "Beaver Ruby Companion"
      },
      {
        id = 50036,
        name = "Rage Bear Companion"
      },
      {
        id = 50037,
        name = "Panda Companion"
      },
      {
        id = 50038,
        name = "Ghidorah Companion"
      },
      {
        id = 50039,
        name = "Crimson Godzilla Companion"
      },
      {
        id = 50040,
        name = "Mini Colossus Companion"
      },
      {
        id = 50041,
        name = "Tiger Companion"
      },
      {
        id = 50042,
        name = "Sonic Companion"
      },
      {
        id = 50043,
        name = "Glacier Penguin Companion"
      },
      {
        id = 50044,
        name = "Ice Cream Bear Companion"
      },
      {
        id = 50045,
        name = "Bunny Companion"
      },
      {
        id = 50046,
        name = "Cursed Boxer Bear Companion"
      },
      {
        id = 50047,
        name = "Kurama Companion"
      }
    }
    local SkinZoneLevelVariants = function(itemId, family)
      itemId = tonumber(itemId) or 0
      if itemId <= 0 then
        return 0
      end
      local s = tostring(itemId)
      if #s == 10 and (family == "bag" or family == "helmet") then
        local prefix = s:sub(1, 6)
        local suffix = s:sub(8)
        if family == "bag" and prefix == "150100" or family == "helmet" and prefix == "150200" then
          return {
            tonumber(prefix .. "1" .. suffix),
            tonumber(prefix .. "2" .. suffix),
            tonumber(prefix .. "3" .. suffix)
          }
        end
      end
      return itemId
    end
    
    function _G.SkinZoneApply()
      pcall(function()
        local cfg = _G.FufuModConfig or {}
        _G.OutfitMap = _G.OutfitMap or {}
        _G.WeaponSkinMap = _G.WeaponSkinMap or {}
        _G.VehicleSkinMap = _G.VehicleSkinMap or {}
        local suit = tonumber(cfg.SkinSuit) or 0
        local bag = tonumber(cfg.SkinBag) or 0
        local helmet = tonumber(cfg.SkinHelmet) or 0
        local gloves = tonumber(cfg.SkinGloveID) or 0
        local pet = tonumber(cfg.SkinPetID) or 0
        _G.OutfitMap.Suit = suit
        _G.OutfitMap.Bag = SkinZoneLevelVariants(bag, "bag")
        _G.OutfitMap.Helmet = SkinZoneLevelVariants(helmet, "helmet")
        _G.OutfitMap.Gloves = gloves
        _G.OutfitMap.Pet = pet
        for _, weapon in ipairs(_G.SkinZoneGuns or {}) do
          local selected = tonumber(cfg["SkinGun_" .. tostring(weapon.key)]) or 0
          if 0 < selected then
            _G.WeaponSkinMap[tonumber(weapon.wid)] = selected
          else
            _G.WeaponSkinMap[tonumber(weapon.wid)] = nil
          end
        end
        for _, vehicle in ipairs(_G.SkinZoneVehicles or {}) do
          local selected = tonumber(cfg["SkinVeh_" .. tostring(vehicle.key)]) or 0
          local baseId = (tonumber(vehicle.vid) or 0) * 1000 + 1
          if 0 < selected and 1 < baseId then
            _G.VehicleSkinMap[baseId] = selected
          elseif 1 < baseId then
            _G.VehicleSkinMap[baseId] = nil
          end
        end
        _G.GrenadeSkinID = tonumber(cfg.SkinGrenadeID) or 0
        _G.TrailSkinID = tonumber(cfg.SkinTrailID) or 0
        if _G.SaveModSettings then
          pcall(_G.SaveModSettings)
        end
        local pc
        pcall(function()
          if _G.slua_GameFrontendHUD then
            pc = _G.slua_GameFrontendHUD:GetPlayerController()
          end
        end)
        local character
        pcall(function()
          if pc and pc.GetPlayerCharacterSafety then
            character = pc:GetPlayerCharacterSafety()
          end
        end)
        if character then
          if _G.equip_character_avatar then
            pcall(_G.equip_character_avatar, character)
          end
          if _G.ApplyWeaponSkins then
            pcall(_G.ApplyWeaponSkins, character)
          end
          if _G.ApplyVehicleSkins then
            pcall(_G.ApplyVehicleSkins, character)
          end
          if _G.HandlePetLogic then
            pcall(_G.HandlePetLogic)
          end
        end
      end)
    end
    
    local _skinZoneUIUtil
    local GetSkinZoneIcon = function(itemId)
      if not itemId or tonumber(itemId) == 0 then
        return ""
      end
      if _skinZoneUIUtil == nil then
        local ok, module = pcall(require, "client.common.ui_util")
        _skinZoneUIUtil = ok and module or false
      end
      if _skinZoneUIUtil and _skinZoneUIUtil.GetItemSmallIcon then
        local ok, iconPath = pcall(_skinZoneUIUtil.GetItemSmallIcon, tonumber(itemId))
        if ok and type(iconPath) == "string" then
          return iconPath
        end
      end
      return ""
    end
    local imageSwitcherUI
    pcall(function()
      local manager = _G.UIManager
      if manager and manager.UI_Config then
        imageSwitcherUI = manager.UI_Config.Setting_Option_ImageSwitcher
      end
    end)
    local BuildSkinZoneRows = function(items, configKey, title, stack)
      stack = stack or {}
      local perGroup = 4
      local groupCount = math.ceil(#(items or {}) / perGroup)
      local siblingKeys = {}
      for group = 1, groupCount do
        siblingKeys[#siblingKeys + 1] = "SZG_" .. configKey .. "_" .. group
      end
      for groupIndex = 0, groupCount - 1 do
        local texts, values, images = {"Close"}, {0}, {""}
        for offset = 1, perGroup do
          local item = items[groupIndex * perGroup + offset]
          if item then
            texts[#texts + 1] = tostring(item.name or item.id)
            values[#values + 1] = tonumber(item.id) or 0
            images[#images + 1] = GetSkinZoneIcon(item.id)
          end
        end
        local groupNumber = groupIndex + 1
        local allowed = {}
        for _, value in ipairs(values) do
          allowed[value] = true
        end
        stack[#stack + 1] = {
          Key = "SZG_" .. configKey .. "_" .. groupNumber,
          UI = imageSwitcherUI or AliasMap.Switcher,
          Text = title .. " · Group " .. groupNumber,
          SwitcherText = texts,
          SwitcherValue = values,
          SwitcherImage = images,
          GetFunc = function()
            local current = tonumber(_G.FufuModConfig[configKey]) or 0
            return allowed[current] and current or 0
          end,
          SetFunc = function(_, value)
            _G.FufuModConfig[configKey] = tonumber(value) or 0
            _G.SaveModSettings()
            if _G.SkinZoneApply then
              _G.SkinZoneApply()
            end
            pcall(function()
              local ticker = require("common.time_ticker")
              local refresh = function()
                if EventSystem and EVENTTYPE_SETTING and EVENTID_SETTING_OPTION_FORCEUPDATE then
                  for _, key in ipairs(siblingKeys) do
                    EventSystem:postEvent(EVENTTYPE_SETTING, EVENTID_SETTING_OPTION_FORCEUPDATE, key)
                  end
                end
              end
              if ticker and ticker.AddTimerOnce then
                ticker.AddTimerOnce(0.1, refresh)
              else
                refresh()
              end
            end)
            return true
          end
        }
      end
      return stack
    end
    local BuildSkinZoneWeaponStack = function()
      local stack = {}
      for _, weapon in ipairs(_G.SkinZoneGuns or {}) do
        stack[#stack + 1] = {
          Key = "SZW_" .. weapon.key .. "_T",
          UI = AliasMap.Title,
          Text = "── " .. weapon.name .. " ──"
        }
        local items = {}
        for index, id in ipairs(weapon.ids or {}) do
          items[#items + 1] = {
            id = id,
            name = (weapon.names or {})[index] or tostring(id)
          }
        end
        BuildSkinZoneRows(items, "SkinGun_" .. weapon.key, weapon.name, stack)
      end
      return stack
    end
    local BuildSkinZoneVehicleStack = function()
      local stack = {}
      for _, vehicle in ipairs(_G.SkinZoneVehicles or {}) do
        stack[#stack + 1] = {
          Key = "SZV_" .. vehicle.key .. "_T",
          UI = AliasMap.Title,
          Text = "── " .. vehicle.name .. " ──"
        }
        local items = {}
        for index, id in ipairs(vehicle.ids or {}) do
          items[#items + 1] = {
            id = id,
            name = (vehicle.names or {})[index] or tostring(id)
          }
        end
        BuildSkinZoneRows(items, "SkinVeh_" .. vehicle.key, vehicle.name, stack)
      end
      return stack
    end
    local BuildSkinZoneSingleStack = function(items, configKey, title)
      local stack = {
        {
          Key = "SZT_" .. configKey,
          UI = AliasMap.Title,
          Text = "── " .. title .. " ──"
        }
      }
      return BuildSkinZoneRows(items or {}, configKey, title, stack)
    end
    SettingPageDefine.SkinZone = {
      Key = "SkinZone",
      Text = "❮❮SKIN HACK❯❯",
      UIKey = "Setting_Page_Privacy",
      Category = {
        {
          Key = "Cat_ZoneCloth",
          Text = "Outfit Sets",
          Stack = BuildSkinZoneSingleStack(_G.SkinZoneSuits, "SkinSuit", "Outfit Sets")
        },
        {
          Key = "Cat_ZoneWeapon",
          Text = "Gun Skins",
          Stack = BuildSkinZoneWeaponStack()
        },
        {
          Key = "Cat_ZoneHelmet",
          Text = "Helmet Skins",
          Stack = BuildSkinZoneSingleStack(_G.SkinZoneHelmets, "SkinHelmet", "Helmet Skins")
        },
        {
          Key = "Cat_ZoneBag",
          Text = "Backpack Skins",
          Stack = BuildSkinZoneSingleStack(_G.SkinZoneBags, "SkinBag", "Backpack Skins")
        },
        {
          Key = "Cat_ZoneGrenade",
          Text = "Grenade Skins",
          Stack = BuildSkinZoneSingleStack(_G.SkinZoneGrenades, "SkinGrenadeID", "Grenade Skins")
        },
        {
          Key = "Cat_ZoneVehicle",
          Text = "Vehicle Skins",
          Stack = BuildSkinZoneVehicleStack()
        },
        {
          Key = "Cat_ZoneTrail",
          Text = "Trails & Footprints",
          Stack = BuildSkinZoneSingleStack(_G.SkinZoneTrails, "SkinTrailID", "Trails & Footprints")
        },
        {
          Key = "Cat_ZoneGlove",
          Text = "Gloves",
          Stack = BuildSkinZoneSingleStack(_G.SkinZoneGloves, "SkinGloveID", "Gloves")
        },
        {
          Key = "Cat_ZonePet",
          Text = "Pets",
          Stack = BuildSkinZoneSingleStack(_G.SkinZonePets, "SkinPetID", "Pets")
        }
      }
    }
    local replaced = false
    for index = #SettingCatalog, 1, -1 do
      if SettingCatalog[index] and SettingCatalog[index].Key == "SkinZone" then
        SettingCatalog[index] = SettingPageDefine.SkinZone
        replaced = true
        break
      end
    end
    if not replaced then
      table.insert(SettingCatalog, SettingPageDefine.SkinZone)
    end
  end
  local UIManager = _G.UIManager
  if UIManager and not UIManager._IsModMenuHooked then
    local old_ShowUI = UIManager.ShowUI
    
    function UIManager.ShowUI(config, ...)
      local args = {
        ...
      }
      local n = select("#", ...)
      if config and config.keyName and (string.find(string.lower(config.keyName), "setting_main") or string.find(string.lower(config.keyName), "setting")) then
        local catalog = args[1]
        if type(catalog) == "table" then
          local hasModMenu = false
          for _, page in ipairs(catalog) do
            if type(page) == "table" and page.Key == "ModMenu" then
              hasModMenu = true
              break
            end
          end
          if not hasModMenu then
            table.insert(catalog, SettingPageDefine.ModMenu)
          end
          local hasSkinZone = false
          for _, page in ipairs(catalog) do
            if type(page) == "table" and page.Key == "SkinZone" then
              hasSkinZone = true
              break
            end
          end
          if not hasSkinZone and SettingPageDefine.SkinZone then
            table.insert(catalog, SettingPageDefine.SkinZone)
          end
        end
      end
      local table_unpack = table.unpack or unpack
      return old_ShowUI(config, table_unpack(args, 1, n))
    end
    
    UIManager._IsModMenuHooked = true
  end
end

local ShowFufuModVIPMenu = function()
  if _G.FufuModMenuAlreadyShown then
    return
  end
  if _G.FufuModState.MenuStep ~= 0 then
    return
  end
  pcall(function()
    local Msg = require("client.slua.logic.common.logic_common_msg_box")
    if not Msg or not Msg.Show then
      return
    end
    local Step_ScamAlert = function()
      Msg.Show(1, "WARNING", "Telegram : @Riskibambela", function()
        local Web = require("client.slua.logic.url.logic_webview_sdk")
        if Web and Web.OpenURL then
          Web:OpenURL("https://t.me/MbXnDjtTDlQ1NWVl")
        end
      end, function()
      end, "JOIN", "CLOSE")
      _G.FufuModState.MenuStep = 99
      _G.FufuModMenuAlreadyShown = true
    end
    local Step_Welcome = function()
      Msg.Show(1, "WELCOME", "PAKS ESP LUA VIP BY @RISKIBAMBELA FULLY SAFE & PLAY SMART AVOID REPOR.", function()
        _G.InitModMenuTab()
        Notify("VIP MOD MENU BY @Riskibambela to toggle features!")
        Step_ScamAlert()
      end, function()
      end, "OKEY", "CLOSE")
    end
    _G.FufuModState.MenuStep = 1
    Step_Welcome()
  end)
end
local ShowBypassPopup = function()
  if _G.BypassPopupShown then
    return
  end
  _G.BypassPopupShown = true
  pcall(function()
    local CommonMsgBoxMgr = require("client.slua.logic.common.logic_common_msg_box")
    local Web = require("client.slua.logic.url.logic_webview_sdk")
    local onClickTele = function()
      Web:OpenURL("https://t.me/MbXnDjtTDlQ1NWVl")
    end
    local msg = [[
Warning !!

PAKS MOD BY @RISKIBAMBELA
CHANEL TELEGRAM @BAN
SETIAP PEMBELIAN VIP AKAN DI MASUKAN KEDALAM GRUP VIP - JIKA ANDA TIDAK MASUK GRUP VIP ANDA DI SCAM/TIPU

TELEGRAM PEMBUAT @Riskibambela]]
    CommonMsgBoxMgr.Show(2, "#NOTES FROM ADMIN", msg, onClickTele, nil, "TELEGRAM")
  end)
end
local InitializeGraphicsUnlock = function()
  if isExpired then
    return
  end
  if _G.FufuModState.GraphicsUnlocked or currentTime > limitTime then
    return
  end
  pcall(function()
    local SettingCfg = require("client.logic.setting.setting_config")
    local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
    if SettingCfg then
      if SettingCfg.TpViewValue then
        SettingCfg.TpViewValue.max = 160
      end
      if SettingCfg.FpViewValue then
        SettingCfg.FpViewValue.max = 160
      end
    end
    if GraphicSettingDB and GraphicSettingDB.TpViewValue then
      GraphicSettingDB.TpViewValue.max = 160
    end
  end)
  pcall(function()
    local logic_setting_graphics = require("client.slua.logic.setting.logic_setting_graphics")
    local GSC_FPS = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS")
    local GSC_FPSFT = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT")
    local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
    local KismetMathLibrary = import("KismetMathLibrary") or _G.KismetMathLibrary
    local FLinearColor = import("LinearColor") or _G.FLinearColor
    if logic_setting_graphics then
      local old_SetFPS = logic_setting_graphics.SetFPS
      
      function logic_setting_graphics.SetFPS(gameInstance, FPSLevel)
        if old_SetFPS then
          old_SetFPS(gameInstance, FPSLevel)
        end
        if FPSLevel == 8 then
          gameInstance:ExecuteCMD("t.MaxFPS", "165")
          gameInstance:ExecuteCMD("r.FrameRateLimit", "165")
        end
      end
    end
    if GSC_FPS and GSC_FPS.__inner_impl then
      local fps_impl = GSC_FPS.__inner_impl
      
      function fps_impl:GetMaxFPSLevel()
        return 8, 8
      end
      
      function fps_impl:InitRealSupportFPS()
        local RealSupportFPS = {}
        for i = 1, 8 do
          RealSupportFPS[i] = {true, true}
        end
        if GraphicSettingDB then
          GraphicSettingDB:UpdateUIData(GraphicSettingDB.RealSupportFPS, RealSupportFPS, false)
        end
        return RealSupportFPS
      end
      
      function fps_impl:UpdateSelectedFPSState(selectedLevel)
        if not slua.isValid(self.UIRoot) then
          return
        end
        for level = 2, 8 do
          local name = "NodeFps" .. (({
            [2] = 20,
            [3] = 25,
            [4] = 30,
            [5] = 40,
            [6] = 60,
            [7] = 90,
            [8] = 120
          })[level] or 120)
          local widget = self.UIRoot[name]
          if slua.isValid(widget) then
            widget:SetIsEnabled(true)
            pcall(function()
              widget:SetRenderOpacity(1.0)
            end)
            do
              local switcher = self.UIRoot["WidgetSwitcher_" .. level]
              if slua.isValid(switcher) then
                switcher:SetActiveWidgetIndex(level == selectedLevel and 0 or 1)
              end
            end
          end
        end
      end
    end
    if GSC_FPSFT and GSC_FPSFT.__inner_impl then
      local ft_impl = GSC_FPSFT.__inner_impl
      local NMinFPS, NStep = 90, 5
      local clamp = function(value, min, max)
        if value < min then
          return min
        end
        if max < value then
          return max
        end
        return value
      end
      local lerp = function(a, b, t)
        return a + (b - a) * t
      end
      local _getColorByPercent = function(start, finish, percent)
        if not FLinearColor then
          return nil
        end
        return FLinearColor(lerp(start.R, finish.R, percent), lerp(start.G, finish.G, percent), lerp(start.B, finish.B, percent), lerp(start.A, finish.A, percent))
      end
      
      function ft_impl:ShowOrHide()
        self:SelfHitTestInvisible()
        if self.InitFPSFTSwitch then
          self:InitFPSFTSwitch()
        end
      end
      
      function ft_impl:InitFPSFTSwitch()
        local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
        if self.UIRoot.Setting_Switch then
          self.UIRoot.Setting_Switch:SetSwitcherEnable2(FPSFineTuneSwitch, true)
        end
        if self.UIRoot.CanvasPanel_8 then
          self:SetWidgetVisible(self.UIRoot.CanvasPanel_8, FPSFineTuneSwitch)
        end
        if self.UIRoot.WidgetSwitcher_0 then
          self.UIRoot.WidgetSwitcher_0:SetActiveWidgetIndex(2)
        end
        if self.InitFPSFTValue165 then
          self:InitFPSFTValue165()
        end
      end
      
      function ft_impl:InitFPSFTValue165()
        local itemRoot = self.UIRoot
        local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
        local FPSFineTuneNum = 165
        if FPSFineTuneSwitch then
          FPSFineTuneNum = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneNum) or 165
          itemRoot.Slider_screen3:SetLocked(false)
          if FLinearColor then
            itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 1.0, 1.0, 1.0))
            itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 1.0, 1.0, 1.0))
          end
        else
          itemRoot.Slider_screen3:SetLocked(true)
          if FLinearColor then
            itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 0.625, 0.6, 1))
            itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 0.625, 0.6, 1.0))
          end
        end
        local FPSFineTunePer = (FPSFineTuneNum - NMinFPS) / (165 - NMinFPS)
        itemRoot.Veihclescreen3:SetText(tostring(FPSFineTuneNum))
        itemRoot.Slider_screen3:SetValue(FPSFineTunePer)
        itemRoot.ProgressBar_screen3:SetPercent(FPSFineTunePer)
        if FLinearColor then
          local startColor = FLinearColor(1.0, 1.0, 1.0, 1.0)
          local midColor = FLinearColor(1.0, 0.54, 0.11, 1.0)
          local endColor = FLinearColor(1.0, 0.23, 0.15, 1.0)
          local sliderColor = FPSFineTunePer < 0.4 and startColor or _getColorByPercent(midColor, endColor, (FPSFineTunePer - 0.4) / 0.6)
          itemRoot.Slider_screen3:SetSliderHandleColor(sliderColor)
        end
      end
      
      function ft_impl:OnFPSFTValueChange3(FPSFineTuneNum)
        GraphicSettingDB:UpdateUIData(GraphicSettingDB.FPSFineTuneNum, FPSFineTuneNum)
        if self.InitFPSFTValue165 then
          self:InitFPSFTValue165()
        end
        if self:GetParentUI() then
          self:GetParentUI():SetDirty(true)
        end
        local gameInstance = GraphicSettingDB.GetGameInstance and GraphicSettingDB.GetGameInstance()
        if gameInstance then
          gameInstance:ExecuteCMD("t.MaxFPS", tostring(FPSFineTuneNum))
          gameInstance:ExecuteCMD("r.FrameRateLimit", tostring(FPSFineTuneNum))
        end
      end
      
      function ft_impl:OnFPSFTSliderValueChange3(value)
        if GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch) and KismetMathLibrary then
          local FPSFineTuneNum = KismetMathLibrary.FCeil(value * (165 - NMinFPS) / NStep) * NStep + NMinFPS
          self:OnFPSFTValueChange3(clamp(FPSFineTuneNum, NMinFPS, 165))
        end
      end
      
      ft_impl.OnFPSFTAdd = ft_impl.OnFPSFTAdd3
      ft_impl.OnFPSFTMinus = ft_impl.OnFPSFTMinus3
      ft_impl.OnFPSFTAdd2 = ft_impl.OnFPSFTAdd3
      ft_impl.OnFPSFTMinus2 = ft_impl.OnFPSFTMinus3
      ft_impl.OnFPSFTSliderValueChange = ft_impl.OnFPSFTSliderValueChange3
      ft_impl.OnFPSFTSliderValueChange2 = ft_impl.OnFPSFTSliderValueChange3
    end
  end)
  _G.FufuModState.GraphicsUnlocked = true
  Notify("Graphics & FPS 165Hz Unlocked (Upgraded Version)")
end
local InitializeNativeESP = function()
  if _G.FufuModState.NativeESPReady then
    return
  end
  pcall(function()
    local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
    local currentMarkCfg = GamePlayTools.GetCurrentConfig("ScreenMarkConfig")
    local ApplyCfg = function(cfg)
      if not cfg then
        return
      end
      if cfg[1006] then
        cfg[1006].bBindBlocked = true
        cfg[1006].bBindOutScreen = true
        cfg[1006].MaxWidgetNum = 99
        cfg[1006].MaxShowDistance = 6000000
        cfg[1006].bScaleByDistance = false
        cfg[1006].BindSocketName = "root"
        cfg[1006].bUseLuaWorldSocketName = true
        cfg[1006].WorldPositionOffset = FVector(0, 0, -30)
      end
      cfg[8888] = {
        UIPathName = "/Game/Mod/EvoBase/BluePrints/UIBP/QuickSign/QuickSign_TipHitEnemy_UIBP_New.QuickSign_TipHitEnemy_UIBP_New_C",
        MaxWidgetNum = 99,
        MaxShowDistance = 6000000,
        bBindOutScreen = true,
        bBindBlocked = true,
        bIsBindingActor = true,
        BindSocketName = "head",
        bUseLuaWorldSocketName = true,
        WorldPositionOffset = FVector(0, 0, 30),
        bNeedPreLoad = true,
        Priority = 2
      }
      cfg[9999] = {
        UIPathName = "/Game/Mod/EvoBase/BluePrints/UIBP/QuickSign/QuickSign_TipHitEnemy_UIBP_New.QuickSign_TipHitEnemy_UIBP_New_C",
        MaxWidgetNum = 99,
        MaxShowDistance = 6000000,
        bBindOutScreen = true,
        bBindBlocked = true,
        bIsBindingActor = true,
        BindSocketName = "head",
        bUseLuaWorldSocketName = true,
        WorldPositionOffset = FVector(0, 0, 50),
        bNeedPreLoad = true,
        Priority = 2
      }
    end
    ApplyCfg(currentMarkCfg)
    for k, cfg in pairs(package.loaded) do
      if type(k) == "string" and string.find(k, "ScreenMarkConfig") and type(cfg) == "table" then
        ApplyCfg(cfg)
      end
    end
  end)
  _G.FufuModState.NativeESPReady = true
  Notify("Native ESP System Initialized")
end
local GetAllSkeletalMeshes = function(enemy, markData)
  local curTime = os.clock()
  if markData and markData.CachedMeshes and markData.CachedMeshTime and curTime - markData.CachedMeshTime < 3.0 then
    local validMeshes = {}
    for _, cachedMesh in ipairs(markData.CachedMeshes) do
      if Valid(cachedMesh) then
        table.insert(validMeshes, cachedMesh)
      end
    end
    markData.CachedMeshes = validMeshes
    return validMeshes
  end
  local meshes = {}
  if Valid(enemy.Mesh) then
    table.insert(meshes, enemy.Mesh)
  end
  pcall(function()
    local SkeletalMeshClass = import("SkeletalMeshComponent")
    if SkeletalMeshClass and type(enemy.GetComponentsByClass) == "function" then
      local childs = enemy:GetComponentsByClass(SkeletalMeshClass)
      if childs then
        local count = type(childs.Num) == "function" and childs:Num() or #childs
        for i = 1, count do
          local comp = type(childs.Get) == "function" and childs:Get(i - 1) or childs[i]
          if Valid(comp) and comp ~= enemy.Mesh then
            table.insert(meshes, comp)
          end
        end
      end
    end
  end)
  if markData then
    markData.CachedMeshes = meshes
    markData.CachedMeshTime = curTime
  end
  return meshes
end
local ApplyColorBodyNew = function(enemy, markData)
  pcall(function()
    if not _G.FufuModState.ConsoleNewWallReady then
      local KismetSystemLibrary = import("KismetSystemLibrary")
      local world = slua.getWorld()
      if KismetSystemLibrary and world then
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.EnableDrawDyeingColor 1")
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.CustomDepth 3")
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.IdeaOutline.Enable 1")
        KismetSystemLibrary.ExecuteConsoleCommand(world, "r.Highlight.Enable 1")
        _G.FufuModState.ConsoleNewWallReady = true
      end
    end
    local meshes = GetAllSkeletalMeshes(enemy, markData)
    local weapon
    pcall(function()
      weapon = enemy:GetCurrentWeapon()
    end)
    if slua.isValid(weapon) and slua.isValid(weapon.Mesh) then
      table.insert(meshes, weapon.Mesh)
    end
    local isBot = markData.AK_IS_BOT or false
    local currentMeshCount = #meshes
    local stateHash = (isBot and "BOT" or "PLAYER") .. "_" .. tostring(currentMeshCount)
    if markData.LastColorNewHash == stateHash and markData.ColorNewApplied then
      return
    end
    markData.LastColorNewHash = stateHash
    markData.ColorNewApplied = true
    local LinearColorClass = import("LinearColor") or _G.FLinearColor
    local visibleColorRGB = GetAppliedColor(_G.ColorConfig.VisibleColor or 4, _G.ColorConfig.Brightness or 25)
    local invisibleColorRGB = GetAppliedColor(_G.ColorConfig.InvisibleColor or 1, _G.ColorConfig.Brightness or 25)
    local glowIntensity = _G.ColorConfig.Glow or 3.0
    local visColor = LinearColorClass and LinearColorClass(visibleColorRGB.R / 255 * glowIntensity, visibleColorRGB.G / 255 * glowIntensity, visibleColorRGB.B / 255 * glowIntensity, 1.0) or {
      R = visibleColorRGB.R,
      G = visibleColorRGB.G,
      B = visibleColorRGB.B,
      A = 255
    }
    local occColor = LinearColorClass and LinearColorClass(invisibleColorRGB.R / 255, invisibleColorRGB.G / 255, invisibleColorRGB.B / 255, 1.0) or {
      R = invisibleColorRGB.R,
      G = invisibleColorRGB.G,
      B = invisibleColorRGB.B,
      A = 1
    }
    for _, mesh in ipairs(meshes) do
      if Valid(mesh) then
        pcall(function()
          if type(mesh.SetDrawDyeing) == "function" then
            mesh:SetDrawDyeing(true)
            mesh:SetDrawDyeingMode(1)
            mesh:SetVisibleDyeingColor(visColor)
            mesh:SetOccludedDyeingColor(occColor)
            mesh:SetDyeingColorFadeDistance(99999.0)
            mesh:SetDyeingColorMinMaxDistance(0.0, 99999.0)
            mesh:SetDrawHighlight(true)
            mesh:OverrideHighlightColor(visColor)
            mesh:SetHighlightCanBeOccluded(false)
            mesh:SetDrawIdeaOutline(true)
            mesh:SetIdeaOutlineNew(true)
            mesh:SetIdeaOutlineOcclusionHighlight(true)
            mesh:OverrideIdeaOutlineColor(visColor)
            mesh:SetIdeaOutlineOcclusionColor(occColor)
            mesh:OverrideIdeaOutlineThickness(20)
            mesh:SetIdeaOverrideOutlineAndOcclusion(true)
            mesh:SetRenderCustomDepth(true)
            mesh:SetCustomDepthStencilValue(255)
          end
        end)
      end
    end
  end)
end
local UndoColorBodyNew = function(enemy, markData)
  pcall(function()
    if markData.ColorNewApplied then
      local meshes = GetAllSkeletalMeshes(enemy, markData)
      local weapon
      pcall(function()
        weapon = enemy:GetCurrentWeapon()
      end)
      if slua.isValid(weapon) and slua.isValid(weapon.Mesh) then
        table.insert(meshes, weapon.Mesh)
      end
      for _, mesh in ipairs(meshes) do
        if Valid(mesh) then
          pcall(function()
            if type(mesh.SetDrawDyeing) == "function" then
              mesh:SetDrawDyeing(false)
              mesh:SetDrawHighlight(false)
              mesh:SetDrawIdeaOutline(false)
              mesh:SetRenderCustomDepth(false)
            end
          end)
        end
      end
      markData.ColorNewApplied = false
      markData.LastColorNewHash = ""
    end
  end)
end
local MainLoop = function()
  if _G.FufuModConfig and _G.FufuModConfig.EspV2Enabled and _G.ClearVisionV2Sync then
    pcall(_G.ClearVisionV2Sync)
  end
  if isExpired then
    return
  end
  if _G.FufuModState.CustomTextData == nil then
    _G.FufuModState.CustomTextData = {
      OuterSpeed = 10,
      InnerSpeed = 10,
      HRecoil = 0.3,
      VRecoil = 0.3,
      IpadViewFOV = 120
    }
  end
  EnsureAimbotForceTextDefaults()
  local okData, GameplayData = pcall(require, "GameLua.GameCore.Data.GameplayData")
  if not okData or not GameplayData then
    return
  end
  local pc = GameplayData.GetPlayerController()
  local localPlayer
  if Valid(pc) then
    localPlayer = pc:GetPlayerCharacterSafety()
  end
  if not Valid(localPlayer) then
    if _G.FufuModState.TrackedMarks then
      for markId, _ in pairs(_G.FufuModState.TrackedMarks) do
        SafeRemoveMark(markId)
      end
    end
    _G.FufuModState.TrackedMarks = {}
    for key, data in pairs(_G.FufuModState.EnemyMarks) do
      if data and data.MIDs then
        for meshStr, midTable in pairs(data.MIDs) do
          for k, _ in pairs(midTable) do
            midTable[k] = nil
          end
        end
        data.MIDs = nil
      end
    end
    _G.FufuModState.EnemyMarks = {}
    _G.FufuModState.PrevGraphicsState = {}
    return
  end
  local Cached_PPM
  pcall(function()
    Cached_PPM = import("PostProcessManager").GetInstance()
  end)
  local Cached_SecurityCommonUtils
  pcall(function()
    Cached_SecurityCommonUtils = require("GameLua.Mod.BaseMod.Common.Security.SecurityCommonUtils")
  end)
  local Cached_MyHUD = pc and pc.MyHUD or nil
  if _G.FufuModConfig.UnlockFPS then
    InitializeGraphicsUnlock()
  end
  InitializeNativeESP()
  ShowFufuModVIPMenu()
  pcall(function()
    local isAiming = false
    if localPlayer.bIsWeaponAiming or localPlayer.bIsGunADS then
      isAiming = true
    end
    local currentVehicle = localPlayer.CurrentVehicle or type(localPlayer.GetVehicle) == "function" and localPlayer:GetVehicle()
    local isInVehicle = Valid(currentVehicle) or localPlayer.bIsInVehicle
    local uTPPCam = localPlayer.ThirdPersonCameraComponent
    local uVehCam = localPlayer.VehicleCameraComponent
    local camMgr = pc.PlayerCameraManager
    if isAiming then
      if _G.FufuModConfig.IpadViewScope and _G.FufuModState.CustomTextData then
        local targetScope = _G.FufuModState.CustomTextData.IpadViewScopeFOV or 60
        if type(pc.FOV) == "function" then
          pc:FOV(targetScope)
        end
        if Valid(camMgr) then
          camMgr.DefaultFOV = targetScope
          if type(camMgr.SetFOV) == "function" then
            camMgr:SetFOV(targetScope)
          end
        end
      else
        if type(pc.FOV) == "function" then
          pc:FOV(0)
        end
        if Valid(camMgr) and type(camMgr.UnlockFOV) == "function" then
          camMgr:UnlockFOV()
        end
      end
      return
    end
    if not isInVehicle or not _G.FufuModConfig.IpadViewVehicle then
      if type(pc.FOV) == "function" then
        pc:FOV(0)
      end
      if Valid(camMgr) and type(camMgr.UnlockFOV) == "function" then
        camMgr:UnlockFOV()
      end
    end
    if not isInVehicle then
      if _G.FufuModConfig.IpadView and _G.FufuModState.CustomTextData then
        local targetTPP = _G.FufuModState.CustomTextData.IpadViewFOV or 120
        if Valid(uTPPCam) and uTPPCam.FieldOfView ~= targetTPP then
          uTPPCam.FieldOfView = targetTPP
        end
      elseif Valid(uTPPCam) and uTPPCam.FieldOfView ~= 90 then
        uTPPCam.FieldOfView = 90
      end
    end
    if isInVehicle then
      if _G.FufuModConfig.IpadViewVehicle and _G.FufuModState.CustomTextData then
        local targetVeh = _G.FufuModState.CustomTextData.IpadViewVehicleFOV or 120
        if Valid(uVehCam) and uVehCam.FieldOfView ~= targetVeh then
          uVehCam.FieldOfView = targetVeh
        end
        if 90 < targetVeh then
          if type(pc.FOV) == "function" then
            pc:FOV(targetVeh)
          end
          if Valid(camMgr) then
            camMgr.DefaultFOV = targetVeh
            if type(camMgr.SetFOV) == "function" then
              camMgr:SetFOV(targetVeh)
            end
          end
        end
      elseif Valid(uVehCam) and uVehCam.FieldOfView ~= 90 then
        uVehCam.FieldOfView = 90
      end
    end
  end)
  pcall(function()
    local ui_util = require("client.common.ui_util")
    if ui_util then
      local vp = ui_util.GetViewportSize()
      if vp then
        _G.__AimTouch_ViewportX = vp.X
        _G.__AimTouch_CenterX = vp.X * 0.5
        _G.__AimTouch_CenterY = vp.Y * 0.5
      end
    end
    local wName = ""
    local weapon = localPlayer.WeaponManagerComponent and localPlayer.WeaponManagerComponent.CurrentWeaponReplicated
    if not weapon and type(localPlayer.GetCurrentShootWeapon) == "function" then
      weapon = localPlayer:GetCurrentShootWeapon()
    end
    if slua.isValid(weapon) then
      wName = type(weapon.GetWeaponName) == "function" and weapon:GetWeaponName() or ""
      local wID = type(weapon.GetWeaponID) == "function" and weapon:GetWeaponID() or 0
      if 1030000 <= wID and wID < 1040000 or wName:find("S686") or wName:find("S1897") or wName:find("S12") or wName:find("DBS") or wName:find("M1014") then
        _G.__AimTouch_WeaponType = "SHOTGUN"
      elseif wName:find("Kar98") or wName:find("M24") or wName:find("AWM") or wName:find("Mosin") or wName:find("Win94") or wName:find("AMR") or wName:find("SKS") or wName:find("SLR") or wName:find("Mini") or wName:find("Mk14") or wName:find("QBU") or wName:find("Mk12") or wName:find("VSS") then
        _G.__AimTouch_WeaponType = "SNIPER"
      elseif wName:lower():find("mortar") or wName:lower():find("cối") then
        _G.__AimTouch_WeaponType = "MORTAR"
      else
        _G.__AimTouch_WeaponType = "NORMAL"
      end
    else
      _G.__AimTouch_WeaponType = "NORMAL"
    end
  end)
  if _G.FovCircleOverlay then
    pcall(function()
      _G.FovCircleOverlay.Update(pc, localPlayer)
    end)
  end
  if _G.FufuModConfig.ModSkin then
    if not _G.TDSkinLoopStarted then
      if _G.InitializeSkinModSystem then
        _G.InitializeSkinModSystem()
      end
      if _G.ForceRefreshSkinMaps then
        _G.ForceRefreshSkinMaps()
      end
      _G.TDSkinLoopStarted = true
      if not _G.KillInfoCounterHacked and _G.ForceEnableKillCounterUI then
        _G.ForceEnableKillCounterUI()
      end
    end
    _G.FufuModState.SkinWasApplied = true
    local curTime = os.clock()
    if not _G.LastSkinUpdateTime or curTime - _G.LastSkinUpdateTime > 1.5 then
      _G.LastSkinUpdateTime = curTime
      pcall(function()
        local isAlive = type(localPlayer.IsAlive) == "function" and localPlayer:IsAlive() or true
        if isAlive then
          if _G.ReadLiveConfig then
            _G.ReadLiveConfig()
          end
          if _G.equip_character_avatar then
            _G.equip_character_avatar(localPlayer)
          end
          if _G.ApplyWeaponSkins then
            _G.ApplyWeaponSkins(localPlayer)
          end
          if _G.ApplyVehicleSkins then
            _G.ApplyVehicleSkins(localPlayer)
          end
          if _G.HandlePetLogic then
            _G.HandlePetLogic()
          end
          if _G.DeadBox_TemperRequest and _G.NeedCheckDeadBoxTimer > 0 then
            _G.DeadBox_TemperRequest(pc)
          end
        end
      end)
    end
  else
    if _G.FufuModState.SkinWasApplied then
      _G.OutfitMap = {}
      _G.WeaponSkinMap = {}
      _G.VehicleSkinMap = {}
      pcall(function()
        local WeaponManager = localPlayer:GetWeaponManager()
        if Valid(WeaponManager) then
          for slot = 1, 3 do
            local Weapon = WeaponManager:GetInventoryWeaponByPropSlot(slot)
            if Valid(Weapon) and Valid(Weapon.synData) then
              do
                local WeaponID = Weapon:GetWeaponID()
                local SkinData = Weapon.synData:Get(7)
                if SkinData and SkinData.defineID then
                  SkinData.defineID.TypeSpecificID = WeaponID
                  Weapon.synData:Set(7, SkinData)
                  if Weapon.SetWeaponAvatarID then
                    pcall(function()
                      Weapon:SetWeaponAvatarID(WeaponID)
                    end)
                  end
                  if Weapon.DelayHandleAvatarMeshChanged then
                    pcall(function()
                      Weapon:DelayHandleAvatarMeshChanged()
                    end)
                  end
                end
              end
            end
          end
        end
        local Vehicle = localPlayer:GetCurrentVehicle()
        if Valid(Vehicle) then
          local VehicleAvatar = Vehicle.VehicleAvatar or Vehicle.VehicleAvatarComponent_BP or Vehicle:GetAvatarComponent()
          if Valid(VehicleAvatar) and type(VehicleAvatar.GetDefaultAvatarID) == "function" then
            local defId = VehicleAvatar:GetDefaultAvatarID()
            if VehicleAvatar.ChangeItemAvatar then
              VehicleAvatar:ChangeItemAvatar(defId, true)
            end
          end
        end
        if localPlayer.AvatarComponent2 and type(localPlayer.AvatarComponent2.OnRep_BodySlotStateChanged) == "function" then
          localPlayer.AvatarComponent2:OnRep_BodySlotStateChanged()
        end
      end)
      _G.FufuModState.SkinWasApplied = false
    end
    _G.TDSkinLoopStarted = false
  end
  pcall(function()
    if Valid(pc) then
      if pc.HiggsBoson then
        pc.HiggsBoson.bMHActive = false
        pc.HiggsBoson.bCallPreReplication = false
      end
      if pc.HiggsBosonComponent then
        pc.HiggsBosonComponent.bMHActive = false
        pc.HiggsBosonComponent.bCallPreReplication = false
      end
    end
  end)
  pcall(function()
    if _G.FufuModConfig.CustomAimbot and localPlayer.bIsWeaponFiring and localPlayer.bIsGunADS then
      local outerRecoilVal = _G.FufuModState.CustomTextData.OuterRecoil or 0
      if 0 < outerRecoilVal then
        local curTime = os.clock()
        if not _G.RecoilTargetCacheTime or curTime - _G.RecoilTargetCacheTime > 0.2 then
          _G.RecoilTargetCacheTime = curTime
          _G.HasRecoilTargetCached = false
          local ui_util = require("client.common.ui_util")
          if ui_util then
            local viewportSize = ui_util.GetViewportSize()
            if viewportSize then
              local centerX = viewportSize.X * 0.5
              local centerY = viewportSize.Y * 0.5
              local FOV_RADIUS = 0.06 * (viewportSize.X / 2.0)
              local enemies = _G.GetEnemyTargetsFromActors(40000)
              if enemies and 0 < #enemies then
                local FVector2D = import("Vector2D")
                for _, target in ipairs(enemies) do
                  if slua.isValid(target) and target.HealthStatus ~= 1 then
                    local tPos = type(target.K2_GetActorLocation) == "function" and target:K2_GetActorLocation() or nil
                    if tPos then
                      local screen = FVector2D()
                      if pc:ProjectWorldLocationToScreen(tPos, screen, false) and 0 < screen.X and 0 < screen.Y then
                        local dx = screen.X - centerX
                        local dy = screen.Y - centerY
                        if FOV_RADIUS >= math.sqrt(dx * dx + dy * dy) then
                          _G.HasRecoilTargetCached = true
                          break
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
        if _G.HasRecoilTargetCached then
          local currentRot = pc:GetControlRotation()
          if currentRot then
            local pullDownForce = outerRecoilVal / 50.0 * 1.5
            currentRot.Pitch = currentRot.Pitch - pullDownForce
            pc:SetControlRotation(currentRot, "CustomAimbotRecoil")
          end
        end
      end
    else
      _G.HasRecoilTargetCached = false
    end
  end)
  pcall(function()
    local autoComp = localPlayer.AutoAimComp
    if Valid(autoComp) then
      if not _G.FufuModState.OrigAutoAimCompCached then
        _G.FufuModState.OrigAutoAimCompCached = {
          bOnlyHitHead = autoComp.bOnlyHitHead,
          HeadBoneName = autoComp.HeadBoneName,
          Bones = autoComp.Bones,
          ChestBoneName = autoComp.ChestBoneName,
          PelvisBoneName = autoComp.PelvisBoneName,
          HeadPriority = autoComp.AimAssistConfig and autoComp.AimAssistConfig.HeadPriority,
          ChestPriority = autoComp.AimAssistConfig and autoComp.AimAssistConfig.ChestPriority,
          PelvisPriority = autoComp.AimAssistConfig and autoComp.AimAssistConfig.PelvisPriority
        }
      end
      if _G.FufuModConfig.AutoHead then
        autoComp.bOnlyHitHead = true
        autoComp.HeadBoneName = "Head"
        pcall(function()
          autoComp.Bones = {"Head"}
        end)
        autoComp.ChestBoneName = "Head"
        autoComp.PelvisBoneName = "Head"
        if autoComp.AimAssistConfig then
          autoComp.AimAssistConfig.HeadPriority = 100
          autoComp.AimAssistConfig.ChestPriority = 100
          autoComp.AimAssistConfig.PelvisPriority = 100
        end
      else
        local orig = _G.FufuModState.OrigAutoAimCompCached
        autoComp.bOnlyHitHead = orig.bOnlyHitHead
        autoComp.HeadBoneName = orig.HeadBoneName
        pcall(function()
          autoComp.Bones = orig.Bones or {
            "Spine_01",
            "Pelvis",
            "Head"
          }
        end)
        autoComp.ChestBoneName = orig.ChestBoneName
        autoComp.PelvisBoneName = orig.PelvisBoneName
        if autoComp.AimAssistConfig then
          autoComp.AimAssistConfig.HeadPriority = orig.HeadPriority or 1
          autoComp.AimAssistConfig.ChestPriority = orig.ChestPriority or 1
          autoComp.AimAssistConfig.PelvisPriority = orig.PelvisPriority or 1
        end
      end
    end
  end)
  local now = os.clock()
  pcall(function()
    local lsg = require("client.slua.logic.setting.logic_setting_graphics")
    local gi = lsg.GetGameInstance()
    if gi then
      if _G.FufuModConfig.RemoveGrass and not _G.FufuModState.PrevGraphicsState.RemoveGrass then
        gi:ExecuteCMD("grass.DensityScale", "0")
        gi:ExecuteCMD("grass.DiscardDataOnLoad", "1")
        _G.FufuModState.PrevGraphicsState.RemoveGrass = true
      elseif not _G.FufuModConfig.RemoveGrass and _G.FufuModState.PrevGraphicsState.RemoveGrass then
        gi:ExecuteCMD("grass.DensityScale", "1")
        gi:ExecuteCMD("grass.DiscardDataOnLoad", "0")
        _G.FufuModState.PrevGraphicsState.RemoveGrass = false
      end
      if _G.FufuModConfig.RemoveFog and not _G.FufuModState.PrevGraphicsState.RemoveFog then
        gi:ExecuteCMD("r.SkyAtmosphere", "1")
        gi:ExecuteCMD("r.Fog", "0")
        gi:ExecuteCMD("r.VolumetricFog", "0")
        _G.FufuModState.PrevGraphicsState.RemoveFog = true
      elseif not _G.FufuModConfig.RemoveFog and _G.FufuModState.PrevGraphicsState.RemoveFog then
        gi:ExecuteCMD("r.SkyAtmosphere", "1")
        gi:ExecuteCMD("r.Fog", "1")
        gi:ExecuteCMD("r.VolumetricFog", "1")
        _G.FufuModState.PrevGraphicsState.RemoveFog = false
      end
      if _G.FufuModConfig.WhiteBody and not _G.FufuModState.PrevGraphicsState.WhiteBody then
        gi:ExecuteCMD("r.CharacterDiffuseOffset", "2")
        gi:ExecuteCMD("r.CharacterDiffusePower", "5")
        gi:ExecuteCMD("r.CharacterMinShadowFactor", "100")
        _G.FufuModState.PrevGraphicsState.WhiteBody = true
      elseif not _G.FufuModConfig.WhiteBody and _G.FufuModState.PrevGraphicsState.WhiteBody then
        gi:ExecuteCMD("r.CharacterDiffuseOffset", "0")
        gi:ExecuteCMD("r.CharacterDiffusePower", "1")
        gi:ExecuteCMD("r.CharacterMinShadowFactor", "1")
        _G.FufuModState.PrevGraphicsState.WhiteBody = false
      end
      if _G.FufuModConfig.BlackSky and not _G.FufuModState.PrevGraphicsState.BlackSky then
        gi:ExecuteCMD("r.CylinderMaxDrawHeight", "9999")
        _G.FufuModState.PrevGraphicsState.BlackSky = true
      elseif not _G.FufuModConfig.BlackSky and _G.FufuModState.PrevGraphicsState.BlackSky then
        gi:ExecuteCMD("r.CylinderMaxDrawHeight", "0000")
        _G.FufuModState.PrevGraphicsState.BlackSky = false
      end
    end
  end)
  pcall(function()
    local weapon
    pcall(function()
      local weaponManager = localPlayer.WeaponManagerComponent
      if Valid(weaponManager) and type(weaponManager.GetCurrentWeapon) == "function" then
        weapon = weaponManager:GetCurrentWeapon()
      end
    end)
    if not Valid(weapon) then
      if type(localPlayer.GetCurrentShootWeapon) == "function" then
        weapon = localPlayer:GetCurrentShootWeapon()
      elseif type(localPlayer.GetCurrentWeapon) == "function" then
        weapon = localPlayer:GetCurrentWeapon()
      end
    end
    if Valid(weapon) then
      local entities = {}
      if Valid(weapon.ShootWeaponEntity_GEN_VARIABLE) then
        table.insert(entities, weapon.ShootWeaponEntity_GEN_VARIABLE)
      end
      if Valid(weapon.ShootWeaponEntity) then
        table.insert(entities, weapon.ShootWeaponEntity)
      end
      if Valid(weapon.ShootWeaponComponent) and Valid(weapon.ShootWeaponComponent.ShootWeaponEntityComponent) then
        table.insert(entities, weapon.ShootWeaponComponent.ShootWeaponEntityComponent)
      end
      for _, entity in ipairs(entities) do
        local anyWeaponModOn = _G.FufuModConfig.CustomHRecoil or _G.FufuModConfig.CustomVRecoil or _G.FufuModConfig.LessShake or _G.FufuModConfig.Accuracy or _G.FufuModConfig.Crosshair or _G.FufuModConfig.AutoHead or _G.FufuModConfig.CustomAimbot or _G.FufuModConfig.CustomAimbotClose
        if anyWeaponModOn then
          if not entity.OriginalStatsCached then
            entity.OriginalStatsCached = {
              GameDeviationFactor = entity.GameDeviationFactor,
              GameDeviationAccuracy = entity.GameDeviationAccuracy,
              BulletFireSpeed = entity.BulletFireSpeed,
              ShootInterval = entity.ShootInterval,
              BaseDamage = entity.BaseDamage,
              AccessoriesHRecoilFactor = entity.AccessoriesHRecoilFactor,
              AccessoriesVRecoilFactor = entity.AccessoriesVRecoilFactor,
              RecoilKick = entity.RecoilKick,
              RecoilKickADS = entity.RecoilKickADS,
              AnimationKick = entity.AnimationKick
            }
          end
          if _G.FufuModConfig.CustomHRecoil then
            entity.AccessoriesHRecoilFactor = _G.FufuModState.CustomTextData.HRecoil or 0.3
          end
          if _G.FufuModConfig.CustomVRecoil then
            entity.AccessoriesVRecoilFactor = _G.FufuModState.CustomTextData.VRecoil or 0.3
          end
          if _G.FufuModConfig.LessShake then
            entity.RecoilKickADS = 0.0
            entity.RecoilKickADS = 0.0
            entity.RecoilKickADS = 0.0
          end
          if _G.FufuModConfig.Accuracy then
            entity.GameDeviationAccuracy = 0.0
          end
          if _G.FufuModConfig.Crosshair then
            entity.GameDeviationFactor = 0.0
          end
          if entity.AutoAimingConfig then
            if not entity.OriginalAutoAimCached then
              entity.OriginalAutoAimCached = {
                OuterSpeed = entity.AutoAimingConfig.OuterRange and entity.AutoAimingConfig.OuterRange.Speed,
                InnerSpeed = entity.AutoAimingConfig.InnerRange and entity.AutoAimingConfig.InnerRange.Speed
              }
            end
            if _G.FufuModConfig.AutoHead then
              pcall(function()
                entity.AutoAimingConfig.Bones = {
                  "Head",
                  "Head",
                  "Head"
                }
              end)
            end
            if _G.FufuModConfig.CustomAimbot then
              local speed = _G.FufuModState.CustomTextData.OuterSpeed or 10
              if entity.AutoAimingConfig.OuterRange then
                entity.AutoAimingConfig.OuterRange.Speed = speed
                entity.AutoAimingConfig.OuterRange.RangeRate = 4.5
                entity.AutoAimingConfig.OuterRange.SpeedRate = 1.3
                entity.AutoAimingConfig.OuterRange.RangeRateSight = 1.8
                entity.AutoAimingConfig.OuterRange.SpeedRateSight = 2.2
                entity.AutoAimingConfig.OuterRange.CrouchRate = 1.1
                entity.AutoAimingConfig.OuterRange.ProneRate = 1.0
                entity.AutoAimingConfig.OuterRange.DyingRate = 0.0
              end
              if entity.AutoAimingConfig.InnerRange then
                entity.AutoAimingConfig.InnerRange.Speed = speed
                entity.AutoAimingConfig.InnerRange.RangeRate = 4.5
                entity.AutoAimingConfig.InnerRange.SpeedRate = 1.3
                entity.AutoAimingConfig.InnerRange.RangeRateSight = 1.8
                entity.AutoAimingConfig.InnerRange.SpeedRateSight = 2.2
                entity.AutoAimingConfig.InnerRange.CrouchRate = 1.1
                entity.AutoAimingConfig.InnerRange.ProneRate = 1.0
                entity.AutoAimingConfig.InnerRange.DyingRate = 0.0
              end
            elseif _G.FufuModConfig.CustomAimbotClose then
              local speed = _G.FufuModState.CustomTextData.InnerSpeed or 10
              if entity.AutoAimingConfig.OuterRange then
                entity.AutoAimingConfig.OuterRange.Speed = speed
                entity.AutoAimingConfig.OuterRange.DyingRate = 0.0
              end
              if entity.AutoAimingConfig.InnerRange then
                entity.AutoAimingConfig.InnerRange.Speed = speed
                entity.AutoAimingConfig.InnerRange.DyingRate = 0.0
              end
            end
          end
          entity.FufuModWeaponModsActive = true
        elseif entity.FufuModWeaponModsActive then
          if entity.OriginalStatsCached then
            local orig = entity.OriginalStatsCached
            entity.GameDeviationFactor = orig.GameDeviationFactor
            entity.GameDeviationAccuracy = orig.GameDeviationAccuracy
            entity.BulletFireSpeed = orig.BulletFireSpeed
            entity.ShootInterval = orig.ShootInterval
            entity.BaseDamage = orig.BaseDamage
            entity.AccessoriesHRecoilFactor = orig.AccessoriesHRecoilFactor
            entity.AccessoriesVRecoilFactor = orig.AccessoriesVRecoilFactor
            entity.RecoilKick = orig.RecoilKick
            entity.RecoilKickADS = orig.RecoilKickADS
            entity.AnimationKick = orig.AnimationKick
          end
          if entity.AutoAimingConfig and entity.OriginalAutoAimCached then
            pcall(function()
              entity.AutoAimingConfig.Bones = {
                "Spine_01",
                "Pelvis",
                "Head"
              }
            end)
            if entity.AutoAimingConfig.OuterRange and entity.OriginalAutoAimCached.OuterSpeed then
              entity.AutoAimingConfig.OuterRange.Speed = entity.OriginalAutoAimCached.OuterSpeed
            end
            if entity.AutoAimingConfig.InnerRange and entity.OriginalAutoAimCached.InnerSpeed then
              entity.AutoAimingConfig.InnerRange.Speed = entity.OriginalAutoAimCached.InnerSpeed
            end
          end
          entity.FufuModWeaponModsActive = false
        end
      end
    end
  end)
  pcall(function()
    local allCharacters = {}
    if GameplayData.GetAllPlayerCharacters then
      allCharacters = GameplayData.GetAllPlayerCharacters()
    elseif GameplayData.GameCharacters then
      for _, char in pairs(GameplayData.GameCharacters) do
        table.insert(allCharacters, char)
      end
    end
    local currentValidKeys = {}
    for _, enemy in pairs(allCharacters) do
      if Valid(enemy) and enemy ~= localPlayer then
        currentValidKeys[GetSafeEnemyKey(enemy)] = true
      end
    end
    for key, data in pairs(_G.FufuModState.EnemyMarks) do
      if not currentValidKeys[key] then
        SafeRemoveMark(data.radarMark)
        SafeRemoveMark(data.hpMark)
        SafeRemoveMark(data.distMark)
        if data.MIDs then
          for meshStr, midTable in pairs(data.MIDs) do
            for k, _ in pairs(midTable) do
              midTable[k] = nil
            end
          end
          data.MIDs = nil
        end
        data.enemy = nil
        data.CachedMeshes = nil
        _G.FufuModState.EnemyMarks[key] = nil
      end
    end
    local realCount = 0
    local aiCount = 0
    local mLoc
    pcall(function()
      if type(localPlayer.K2_GetActorLocation) == "function" then
        mLoc = localPlayer:K2_GetActorLocation()
      end
    end)
    for _, enemy in pairs(allCharacters) do
      if Valid(enemy) and enemy ~= localPlayer and enemy.TeamID ~= localPlayer.TeamID then
        local bIsReallyDead = false
        pcall(function()
          if type(enemy.IsDead) == "function" then
            bIsReallyDead = enemy:IsDead()
          elseif enemy.bIsDead ~= nil then
            bIsReallyDead = enemy.bIsDead
          elseif enemy.bIsDeadFlag ~= nil then
            bIsReallyDead = enemy.bIsDeadFlag
          end
          if enemy.HealthStatus ~= nil and enemy.HealthStatus == 2 then
            bIsReallyDead = true
          end
        end)
        local eKey = GetSafeEnemyKey(enemy)
        _G.FufuModState.EnemyMarks[eKey] = _G.FufuModState.EnemyMarks[eKey] or {enemy = enemy}
        local markData = _G.FufuModState.EnemyMarks[eKey]
        markData.enemy = enemy
        if not bIsReallyDead then
          if markData.lastEnemyActor ~= enemy then
            if markData.hpMark then
              SafeRemoveMark(markData.hpMark)
              markData.hpMark = nil
            end
            if markData.hpMark8 then
              SafeRemoveMark(markData.hpMark8)
              markData.hpMark8 = nil
            end
            if markData.distMark then
              SafeRemoveMark(markData.distMark)
              markData.distMark = nil
            end
            if markData.radarMark then
              SafeRemoveMark(markData.radarMark)
              markData.radarMark = nil
            end
            markData.lastEnemyActor = enemy
            markData.LastUIComp = nil
            markData.LastFrameUIState = nil
          end
          local eMesh
          pcall(function()
            eMesh = enemy.Mesh or type(enemy.getAvatarComponent2) == "function" and enemy:getAvatarComponent2() or nil
          end)
          local aLoc
          pcall(function()
            if type(enemy.K2_GetActorLocation) == "function" then
              aLoc = enemy:K2_GetActorLocation()
            end
          end)
          local isBotResult, isStateLoaded = CheckIsAI(enemy, markData)
          local isBot = markData.AK_IS_BOT or false
          local currentMeshCount = 0
          if Valid(eMesh) then
            local tempMeshes = GetAllSkeletalMeshes(enemy, markData)
            currentMeshCount = #tempMeshes
          end
          local isMeshChanged = markData.LastMeshCountWall ~= currentMeshCount
          if _G.FufuModConfig.ColorBodyNew or _G.FufuModConfig.Wallhack then
            if isMeshChanged or not markData.WallhackApplied then
              ApplyColorBodyNew(enemy, markData)
              markData.WallhackApplied = true
              markData.LastMeshCountWall = currentMeshCount
            end
          else
            UndoColorBodyNew(enemy, markData)
            markData.WallhackApplied = false
          end
          local distM = 0
          pcall(function()
            distM = localPlayer:GetDistanceTo(enemy) / 100
          end)
          local currentHp, maxHp = 100, 100
          local showFrameUI = _G.FufuModConfig.Esp5 or _G.FufuModConfig.EspVipPro or _G.FufuModConfig.EspVip
          if showFrameUI then
            pcall(function()
              if enemy.Health then
                currentHp = enemy.Health
              elseif type(enemy.GetHealth) == "function" then
                currentHp = enemy:GetHealth()
              end
              if enemy.HealthMax then
                maxHp = enemy.HealthMax
              elseif type(enemy.GetHealthMax) == "function" then
                maxHp = enemy:GetHealthMax()
              end
            end)
            if maxHp <= 0 then
              maxHp = 100
            end
          end
          local hpRatio = currentHp / maxHp
          if _G.FufuModConfig.EspAntenna then
            pcall(function()
              local MyHUD = Cached_MyHUD
              if Valid(MyHUD) and distM <= 400 then
                local loopCount = 8
                local zStep = 1000
                local baseZ = 105
                local topZ = baseZ + loopCount * zStep
                for i = 1, loopCount do
                  local zOffset = baseZ + i * zStep
                  MyHUD:AddDebugText("|", enemy, 0.06, {
                    X = 0,
                    Y = 0,
                    Z = zOffset
                  }, {
                    X = 0,
                    Y = 0,
                    Z = zOffset
                  }, C_GREEN, true, false, true, nil, 1.2, true)
                end
                MyHUD:AddDebugText("I", enemy, 0.06, {
                  X = 0,
                  Y = 0,
                  Z = topZ + 60
                }, {
                  X = 0,
                  Y = 0,
                  Z = topZ + 60
                }, C_GREEN, true, false, true, nil, 1.5, true)
              end
            end)
          end
          if _G.FufuModConfig.Esp6 then
            pcall(function()
              local MyHUD = Cached_MyHUD
              if not Valid(MyHUD) or not MyHUD.AddDebugText then
                return
              end
              if not Valid(enemy) or not Valid(eMesh) then
                return
              end
              if 250 < distM then
                return
              end
              local headPos = eMesh:GetSocketLocation("head")
              if not headPos then
                return
              end
              local bIsVisible = true
              if pc and type(pc.LineOfSightTo) == "function" then
                bIsVisible = pc:LineOfSightTo(enemy)
              end
              local visibleCol = GetAppliedColor(_G.ColorConfig.VisibleColor or 4, _G.ColorConfig.Brightness or 25)
              local invisibleCol = GetAppliedColor(_G.ColorConfig.InvisibleColor or 1, _G.ColorConfig.Brightness or 25)
              local headColor = bIsVisible and visibleCol or invisibleCol
              MyHUD:AddDebugText("●", enemy, 0.2, {
                X = 0,
                Y = 0,
                Z = 90
              }, {
                X = 0,
                Y = 0,
                Z = 90
              }, headColor, true, false, true, nil, 0.9, true)
            end)
          end
          if showFrameUI then
            pcall(function()
              local SecurityCommonUtils = Cached_SecurityCommonUtils
              local show = true
              if enemy.HealthStatus and SecurityCommonUtils and SecurityCommonUtils.IsHealthStatusAlive and not SecurityCommonUtils.IsHealthStatusAlive(enemy.HealthStatus) then
                show = false
              end
              if show and mLoc and aLoc and SecurityCommonUtils and SecurityCommonUtils.IsVector and SecurityCommonUtils.IsVector(aLoc) and SecurityCommonUtils.IsVector(mLoc) and (aLoc.Z >= 150000 or FVector.Dist2D(mLoc, aLoc) > 50000) then
                show = false
              end
              if show then
                if enemy.Replay_IsEnemyFrameUIExisted and not enemy:Replay_IsEnemyFrameUIExisted() then
                  enemy:Replay_CreateEnemyFrameUI(true, true)
                end
                if enemy.Replay_SetVisiableOfFrameUI then
                  enemy:Replay_SetVisiableOfFrameUI(true)
                end
                if enemy.Replay_UpdateEnemyFrameUI then
                  enemy:Replay_UpdateEnemyFrameUI(hpRatio)
                end
                local uiComp = enemy.EnemyFrameUI or type(enemy.GetEnemyFrameUI) == "function" and enemy:GetEnemyFrameUI()
                if Valid(uiComp) and markData.LastFrameUIState ~= "VISIBLE" then
                  if type(uiComp.SetVisibility) == "function" then
                    uiComp:SetVisibility(0)
                  end
                  if type(uiComp.SetHiddenInGame) == "function" then
                    uiComp:SetHiddenInGame(false)
                  end
                  markData.LastFrameUIState = "VISIBLE"
                end
              end
            end)
          else
            pcall(function()
              if enemy.Replay_SetVisiableOfFrameUI then
                enemy:Replay_SetVisiableOfFrameUI(false)
              end
              local uiComp = enemy.EnemyFrameUI or type(enemy.GetEnemyFrameUI) == "function" and enemy:GetEnemyFrameUI()
              if Valid(uiComp) and markData.LastFrameUIState ~= "HIDDEN" then
                if type(uiComp.SetVisibility) == "function" then
                  uiComp:SetVisibility(2)
                end
                if type(uiComp.SetHiddenInGame) == "function" then
                  uiComp:SetHiddenInGame(true)
                end
                markData.LastFrameUIState = "HIDDEN"
              end
            end)
          end
          if _G.FufuModConfig.EspVipPro then
            pcall(function()
              local hud = Cached_MyHUD
              if not Valid(hud) or not hud.AddDebugText then
                return
              end
              if 400 < distM then
                return
              end
              local hp = enemy.Health or 100
              local maxHp = enemy.HealthMax or 100
              local isKnock = hp <= 0 or enemy.HealthStatus == 1
              local hpPercent = isKnock and 0 or hp / maxHp
              local pctValue = math.floor(hpPercent * 100 + 0.5)
              local pName = ""
              if _G.FufuModConfig.EspName then
                pName = enemy.PlayerName or enemy.PlayerNamePublic or "Enemy"
              end
              local bIsVisible = false
              if pc and type(pc.LineOfSightTo) == "function" then
                bIsVisible = pc:LineOfSightTo(enemy)
              end
              local visibleCol = GetAppliedColor(_G.ColorConfig.VisibleColor or 4, _G.ColorConfig.Brightness)
              local invisibleCol = GetAppliedColor(_G.ColorConfig.InvisibleColor or 1, _G.ColorConfig.Brightness)
              local textColor = {
                R = 255,
                G = 255,
                B = 255,
                A = 255
              }
              if isKnock then
                textColor = {
                  R = 0,
                  G = 0,
                  B = 255,
                  A = 255
                }
              else
                textColor = bIsVisible and visibleCol or invisibleCol
              end
              local prefix = bIsVisible and "▶" or "▶"
              local label = ""
              if isKnock then
                label = pName ~= "" and string.format("%s [♿]", pName) or "♿"
              elseif pName ~= "" then
                label = string.format("%s %s %.0f%%", pName, prefix, pctValue)
              else
                label = string.format("%s %.0f%%", prefix, pctValue)
              end
              hud:AddDebugText(label, enemy, 0.2, {
                X = 0,
                Y = 0,
                Z = 120
              }, {
                X = 0,
                Y = 0,
                Z = 120
              }, textColor, true, false, true, nil, 1.0, true)
            end)
          end
          if _G.FufuModConfig.EspDistance then
            pcall(function()
              local hud = Cached_MyHUD
              if not Valid(hud) or not hud.AddDebugText then
                return
              end
              if 400 < distM then
                return
              end
              local distMeters = math.floor(distM + 0.5)
              local rangeColor = {
                R = 255,
                G = 255,
                B = 255,
                A = 255
              }
              hud:AddDebugText(string.format("%.0fm", distMeters), enemy, 0.3, {
                X = 15,
                Y = 15,
                Z = -15
              }, {
                X = 15,
                Y = 15,
                Z = -15
              }, rangeColor, true, false, true, nil, 0.9, true)
            end)
          end
          if _G.FufuModConfig.EspName and not _G.FufuModConfig.EspVipPro then
            pcall(function()
              local hud = Cached_MyHUD
              if not Valid(hud) or not hud.AddDebugText then
                return
              end
              if 400 < distM then
                return
              end
              local pName = enemy.PlayerName or enemy.PlayerNamePublic or "Enemy"
              if pName == "" then
                return
              end
              local isKnock = (enemy.Health or 100) <= 0 or enemy.HealthStatus == 1
              local bIsVisible = true
              pcall(function()
                if pc and type(pc.LineOfSightTo) == "function" then
                  bIsVisible = pc:LineOfSightTo(enemy)
                end
              end)
              local visibleCol = GetAppliedColor(_G.ColorConfig.VisibleColor or 4, _G.ColorConfig.Brightness)
              local invisibleCol = GetAppliedColor(_G.ColorConfig.InvisibleColor or 1, _G.ColorConfig.Brightness)
              local nameColor = {
                R = 255,
                G = 255,
                B = 255,
                A = 255
              }
              if isKnock then
                nameColor = {
                  R = 0,
                  G = 0,
                  B = 255,
                  A = 255
                }
              else
                nameColor = bIsVisible and visibleCol or invisibleCol
              end
              hud:AddDebugText(pName, enemy, 0.2, {
                X = 0,
                Y = 0,
                Z = 120
              }, {
                X = 0,
                Y = 0,
                Z = 120
              }, nameColor, true, false, true, nil, 1.0, true)
            end)
          end
          if _G.FufuModConfig.EspVip then
            if markData.hpMark == nil then
              markData.hpMark = SafeAddMark(1006, FVector(0, 0, 0), 0, "", 4, enemy)
            end
            if markData.distMark == nil then
              markData.distMark = SafeAddMark(9999, FVector(0, 0, 0), 0, "", 4, enemy)
            end
          else
            if markData.hpMark then
              SafeRemoveMark(markData.hpMark)
              markData.hpMark = nil
            end
            if markData.distMark then
              SafeRemoveMark(markData.distMark)
              markData.distMark = nil
            end
          end
          if _G.FufuModConfig.Esp8 then
            if markData.hpMark8 == nil then
              markData.hpMark8 = SafeAddMark(1006, FVector(0, 0, 0), 0, "", 4, enemy)
            end
          elseif markData.hpMark8 then
            SafeRemoveMark(markData.hpMark8)
            markData.hpMark8 = nil
          end
          if _G.FufuModConfig.EspRadar then
            if not markData.radarMark or markData.radarMark == 0 then
              markData.radarMark = SafeAddMark(8888, FVector(0, 0, 0), 0, "", 4, enemy)
            end
          elseif markData.radarMark and markData.radarMark ~= 0 then
            SafeRemoveMark(markData.radarMark)
            markData.radarMark = nil
          end
          if _G.FufuModConfig.EspOutline then
            pcall(function()
              local outlineHash = tostring(_G.FufuModConfig.OutlineThickness)
              if markData.OutlineState ~= outlineHash then
                local PPM = Cached_PPM
                local avatarComp = type(enemy.getAvatarComponent2) == "function" and enemy:getAvatarComponent2() or nil
                if Valid(avatarComp) and Valid(PPM) then
                  PPM.OutlineThickness = _G.FufuModConfig.OutlineThickness
                  if PPM.OutlineColor then
                    PPM.OutlineColor = {
                      r = 1,
                      g = 0,
                      b = 0,
                      a = 1
                    }
                  end
                  PPM:EnableAvatarOutline(avatarComp, true)
                  markData.OutlineState = outlineHash
                end
              end
            end)
          else
            pcall(function()
              if markData.OutlineState ~= "OFF" then
                local PPM = Cached_PPM
                local avatarComp = type(enemy.getAvatarComponent2) == "function" and enemy:getAvatarComponent2() or nil
                if Valid(avatarComp) and Valid(PPM) then
                  PPM:EnableAvatarOutline(avatarComp, false)
                end
                markData.OutlineState = "OFF"
              end
            end)
          end
        elseif not markData.IsCleanedUp then
          SafeRemoveMark(markData.radarMark)
          markData.radarMark = nil
          SafeRemoveMark(markData.hpMark)
          markData.hpMark = nil
          SafeRemoveMark(markData.hpMark8)
          markData.hpMark8 = nil
          SafeRemoveMark(markData.distMark)
          markData.distMark = nil
          if markData.MIDs then
            for meshStr, midTable in pairs(markData.MIDs) do
              for k, _ in pairs(midTable) do
                midTable[k] = nil
              end
            end
            markData.MIDs = nil
          end
          pcall(function()
            local eObj = markData.enemy
            if Valid(eObj) then
              if eObj.Replay_SetVisiableOfFrameUI then
                eObj:Replay_SetVisiableOfFrameUI(false)
              end
              local uiComp = eObj.EnemyFrameUI or type(eObj.GetEnemyFrameUI) == "function" and eObj:GetEnemyFrameUI()
              if Valid(uiComp) then
                if type(uiComp.SetVisibility) == "function" then
                  uiComp:SetVisibility(2)
                end
                if type(uiComp.SetHiddenInGame) == "function" then
                  uiComp:SetHiddenInGame(true)
                end
              end
            end
            local PPM = Cached_PPM
            local avatarComp = Valid(eObj) and type(eObj.getAvatarComponent2) == "function" and eObj:getAvatarComponent2() or nil
            if Valid(avatarComp) and Valid(PPM) then
              PPM:EnableAvatarOutline(avatarComp, false)
            end
          end)
          markData.IsCleanedUp = true
        end
      end
    end
    if _G.FufuModConfig.ThrowableEnabled then
      pcall(function()
        local MyHUD = Cached_MyHUD
        if Valid(MyHUD) then
          if not _G.CachedGameplayStatics then
            _G.CachedGameplayStatics = import("GameplayStatics")
          end
          if not _G.CachedActorClass_ForBomb then
            _G.CachedActorClass_ForBomb = import("Actor")
          end
          if not _G.CachedProjArray then
            _G.CachedProjArray = slua.Array(UEnums.EPropertyClass.Object, _G.CachedActorClass_ForBomb)
          end
          local ui_util = require("client.common.ui_util")
          local gameInstance = ui_util and ui_util.GetGameInstance()
          if gameInstance and _G.CachedGameplayStatics then
            do
              local curTime = os.clock()
              local scanInterval = 0.5
              local mode = _G.FufuModConfig.ThrowableScanMode or 0
              if mode == 0 then
                scanInterval = 0.5
              elseif mode == 10 then
                scanInterval = 10.0
              elseif mode == 20 then
                scanInterval = 20.0
              end
              if not _G.LastThrowableScanTime or scanInterval <= curTime - _G.LastThrowableScanTime then
                _G.LastThrowableScanTime = curTime
                local allActors = _G.CachedGameplayStatics.GetAllActorsOfClass(gameInstance, _G.CachedActorClass_ForBomb, _G.CachedProjArray)
                local activeThrowables = {}
                local itemThrowables = {}
                if allActors then
                  for _, actor in pairs(allActors) do
                    if slua.isValid(actor) and not actor.bHidden and not actor.bTearOff then
                      local isPendingKill = false
                      pcall(function()
                        if type(actor.IsPendingKill) == "function" then
                          isPendingKill = actor:IsPendingKill()
                        end
                      end)
                      if not isPendingKill then
                        do
                          local nameLower = string.lower(tostring(actor))
                          local bType = 0
                          if string.find(nameLower, "smoke") then
                            bType = 2
                          elseif string.find(nameLower, "burn") or string.find(nameLower, "molotov") then
                            bType = 3
                          elseif string.find(nameLower, "grenade") then
                            bType = 1
                          end
                          if 0 < bType then
                            if string.find(nameLower, "projectile") or string.find(nameLower, "thrown") then
                              table.insert(activeThrowables, {act = actor, type = bType})
                            else
                              table.insert(itemThrowables, {act = actor, type = bType})
                            end
                          end
                        end
                      end
                    end
                  end
                end
                _G.CachedActiveThrowables = activeThrowables
                _G.CachedItemThrowables = itemThrowables
              end
              local DrawThrowables = function(throwableList, isItem, maxDist)
                if not throwableList then
                  return
                end
                for _, item in ipairs(throwableList) do
                  local throwable = item.act
                  local bType = item.type
                  if slua.isValid(throwable) and not throwable.bHidden then
                    do
                      local isPendingKill = false
                      pcall(function()
                        if type(throwable.IsPendingKill) == "function" then
                          isPendingKill = throwable:IsPendingKill()
                        end
                      end)
                      if not isPendingKill then
                        do
                          local skipDraw = false
                          if isItem and _G.CachedActiveThrowables then
                            pcall(function()
                              local loc1 = type(throwable.K2_GetActorLocation) == "function" and throwable:K2_GetActorLocation()
                              if loc1 then
                                for _, actItem in ipairs(_G.CachedActiveThrowables) do
                                  local activeT = actItem.act
                                  if slua.isValid(activeT) then
                                    local loc2 = type(activeT.K2_GetActorLocation) == "function" and activeT:K2_GetActorLocation()
                                    if loc2 then
                                      local dx = loc1.X - loc2.X
                                      local dy = loc1.Y - loc2.Y
                                      local dz = loc1.Z - loc2.Z
                                      if math.sqrt(dx * dx + dy * dy + dz * dz) < 150 then
                                        skipDraw = true
                                        break
                                      end
                                    end
                                  end
                                end
                              end
                            end)
                          end
                          if not skipDraw then
                            do
                              local distM = 0
                              pcall(function()
                                distM = localPlayer:GetDistanceTo(throwable) / 100
                              end)
                              if 0 < distM and maxDist >= distM then
                                do
                                  local displayName = ""
                                  local color
                                  local zOffset = isItem and 15 or 25
                                  local colorIdx = 4
                                  if bType == 1 then
                                    if not _G.FufuModConfig.ThrowableGrenade then
                                      goto lbl_253
                                    end
                                    displayName = isItem and "Grenade" or "GRENADE"
                                    colorIdx = _G.FufuModConfig.ThrowableColor_Grenade or 4
                                    color = GetColorBy7(colorIdx)
                                  elseif bType == 2 then
                                    if not _G.FufuModConfig.ThrowableSmoke then
                                      goto lbl_253
                                    end
                                    displayName = isItem and "Smoke" or "SMOKE"
                                    colorIdx = _G.FufuModConfig.ThrowableColor_Smoke or 4
                                    color = GetColorBy7(colorIdx)
                                  elseif bType == 3 and _G.FufuModConfig.ThrowableMolotov then
                                    displayName = isItem and "Molotov" or "MOLOTOV"
                                    colorIdx = _G.FufuModConfig.ThrowableColor_Molotov or 4
                                    color = GetColorBy7(colorIdx)
                                    goto lbl_127
                                    goto lbl_253
                                    ::lbl_127::
                                    if color then
                                      local text = string.format("%s [%dm]", displayName, math.floor(distM))
                                      local curGameTime = 0
                                      pcall(function()
                                        curGameTime = _G.CachedGameplayStatics.GetTimeSeconds(gameInstance)
                                      end)
                                      local shouldTimerRun = not isItem
                                      if isItem then
                                        pcall(function()
                                          if throwable.bIsPinPulled or throwable.bPinPulled or type(throwable.IsPinPulled) == "function" and throwable:IsPinPulled() then
                                            shouldTimerRun = true
                                          end
                                        end)
                                      end
                                      if shouldTimerRun and 0 < curGameTime then
                                        local timeLeft = -1
                                        pcall(function()
                                          if type(throwable.GetExplosionTime) == "function" then
                                            timeLeft = throwable:GetExplosionTime() - curGameTime
                                          elseif throwable.ExplosionTime then
                                            timeLeft = throwable.ExplosionTime - curGameTime
                                          elseif throwable.ExplodeTime then
                                            timeLeft = throwable.ExplodeTime - curGameTime
                                          end
                                        end)
                                        if timeLeft == -1 or 100 < timeLeft then
                                          _G.ActiveThrowableTimers = _G.ActiveThrowableTimers or {}
                                          local id = tostring(throwable)
                                          if not _G.ActiveThrowableTimers[id] then
                                            _G.ActiveThrowableTimers[id] = curGameTime
                                          end
                                          local elapsed = curGameTime - _G.ActiveThrowableTimers[id]
                                          local maxTime = 5.0
                                          if bType == 1 then
                                            maxTime = 7.0
                                          elseif bType == 2 then
                                            maxTime = 45.0
                                          elseif bType == 3 then
                                            maxTime = 12.0
                                          end
                                          timeLeft = maxTime - elapsed
                                        end
                                        if timeLeft < 0 then
                                          timeLeft = 0
                                        end
                                        if 0.1 < timeLeft then
                                          text = string.format("%s (%.1fs)", text, timeLeft)
                                          if bType == 1 and timeLeft <= 1.5 then
                                            color = {
                                              R = 255,
                                              G = 165,
                                              B = 0,
                                              A = 255
                                            }
                                          end
                                        end
                                      end
                                      pcall(function()
                                        if _G.ActiveThrowableTimers then
                                          for k, v in pairs(_G.ActiveThrowableTimers) do
                                            if 60.0 < curGameTime - v then
                                              _G.ActiveThrowableTimers[k] = nil
                                            end
                                          end
                                        end
                                      end)
                                      local dynamicScale = math.max(0.6, 1.1 - distM / maxDist)
                                      MyHUD:AddDebugText(text, throwable, 0.3, {
                                        X = 0,
                                        Y = 0,
                                        Z = zOffset
                                      }, {
                                        X = 0,
                                        Y = 0,
                                        Z = zOffset
                                      }, color, true, false, true, nil, dynamicScale, true)
                                    end
                                  end
                                end
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                  ::lbl_253::
                end
              end
              DrawThrowables(_G.CachedItemThrowables, true, 50)
              DrawThrowables(_G.CachedActiveThrowables, false, 150)
            end
          end
        end
      end)
    end
    if _G.FufuModConfig.VehicleEnabled then
      pcall(function()
        local MyHUD = Cached_MyHUD
        if Valid(MyHUD) then
          if not _G.CachedGameplayStatics then
            _G.CachedGameplayStatics = import("GameplayStatics")
          end
          if not _G.CachedActorClass_ForVehicle then
            _G.CachedActorClass_ForVehicle = import("STExtraVehicleBase")
          end
          if not _G.CachedVehicleArray then
            _G.CachedVehicleArray = slua.Array(UEnums.EPropertyClass.Object, _G.CachedActorClass_ForVehicle)
          end
          local ui_util = require("client.common.ui_util")
          local gameInstance = ui_util and ui_util.GetGameInstance()
          if gameInstance and _G.CachedGameplayStatics then
            local curTime = os.clock()
            if not _G.LastVehicleScanTime or curTime - _G.LastVehicleScanTime > 1.0 then
              _G.LastVehicleScanTime = curTime
              local allVehicles = _G.CachedGameplayStatics.GetAllActorsOfClass(gameInstance, _G.CachedActorClass_ForVehicle, _G.CachedVehicleArray)
              local activeVehicles = {}
              if allVehicles then
                for _, veh in pairs(allVehicles) do
                  if slua.isValid(veh) and not veh.bHidden and not veh.bTearOff then
                    local isPendingKill = false
                    pcall(function()
                      if type(veh.IsPendingKill) == "function" then
                        isPendingKill = veh:IsPendingKill()
                      end
                    end)
                    if not isPendingKill then
                      do
                        local vehName = "Kendaraan"
                        pcall(function()
                          if type(veh.GetVehicleName) == "function" then
                            vehName = veh:GetVehicleName()
                          elseif veh.VehicleName then
                            vehName = veh.VehicleName
                          end
                        end)
                        local nameLower = string.lower(tostring(vehName) .. tostring(veh))
                        local displayName = "Kendaraan"
                        if string.find(nameLower, "uaz") then
                          displayName = "UAZ"
                        elseif string.find(nameLower, "dacia") then
                          displayName = "Dacia"
                        elseif string.find(nameLower, "buggy") then
                          displayName = "Buggy"
                        elseif string.find(nameLower, "mirado") then
                          displayName = "Mirado"
                        elseif string.find(nameLower, "bike") or string.find(nameLower, "motor") then
                          displayName = "Motor"
                        elseif string.find(nameLower, "scooter") then
                          displayName = "Scooter"
                        elseif string.find(nameLower, "coupe") then
                          displayName = "Coupe RB"
                        elseif string.find(nameLower, "brdm") then
                          displayName = "BRDM"
                        elseif string.find(nameLower, "boat") or string.find(nameLower, "aquarail") then
                          displayName = "Perahu"
                        elseif string.find(nameLower, "glider") then
                          displayName = "Glider"
                        else
                          displayName = "Kendaraan"
                        end
                        table.insert(activeVehicles, {act = veh, name = displayName})
                      end
                    end
                  end
                end
              end
              _G.CachedVehicles = activeVehicles
            end
            if _G.CachedVehicles then
              for _, item in ipairs(_G.CachedVehicles) do
                local veh = item.act
                if slua.isValid(veh) and not veh.bHidden then
                  do
                    local isPendingKill = false
                    pcall(function()
                      if type(veh.IsPendingKill) == "function" then
                        isPendingKill = veh:IsPendingKill()
                      end
                    end)
                    if not isPendingKill then
                      do
                        local isShow = false
                        local colorKey = "VehicleColor_Other"
                        if item.name == "Dacia" then
                          isShow = _G.FufuModConfig.VehicleShowDacia
                          colorKey = "VehicleColor_Dacia"
                        elseif item.name == "UAZ" then
                          isShow = _G.FufuModConfig.VehicleShowUAZ
                          colorKey = "VehicleColor_UAZ"
                        elseif item.name == "Buggy" then
                          isShow = _G.FufuModConfig.VehicleShowBuggy
                          colorKey = "VehicleColor_Buggy"
                        elseif item.name == "Coupe RB" then
                          isShow = _G.FufuModConfig.VehicleShowCoupe
                          colorKey = "VehicleColor_Coupe"
                        elseif item.name == "Mirado" then
                          isShow = _G.FufuModConfig.VehicleShowMirado
                          colorKey = "VehicleColor_Mirado"
                        elseif item.name == "Motor" or item.name == "Scooter" then
                          isShow = _G.FufuModConfig.VehicleShowMotor
                          colorKey = "VehicleColor_Motor"
                        else
                          isShow = _G.FufuModConfig.VehicleShowOther
                          colorKey = "VehicleColor_Other"
                        end
                        if isShow then
                          local distM = 0
                          pcall(function()
                            distM = localPlayer:GetDistanceTo(veh) / 100
                          end)
                          if 0 < distM and distM <= 300 then
                            do
                              local hpStr = ""
                              pcall(function()
                                local hp = veh.HP or type(veh.GetHP) == "function" and veh:GetHP() or 100
                                local maxHp = veh.HPMax or type(veh.GetHPMax) == "function" and veh:GetHPMax() or 100
                                if 0 < maxHp then
                                  hpStr = string.format(" [%d%%]", math.floor(hp / maxHp * 100))
                                end
                              end)
                              local text = string.format("%s%s [%dm]", item.name, hpStr, math.floor(distM))
                              local vehColor = GetColorBy7(_G.FufuModConfig[colorKey] or 4)
                              local dynamicScale = math.max(0.6, 1.1 - distM / 500)
                              MyHUD:AddDebugText(text, veh, 0.3, {
                                X = 0,
                                Y = 0,
                                Z = 50
                              }, {
                                X = 0,
                                Y = 0,
                                Z = 50
                              }, vehColor, true, false, true, nil, dynamicScale, true)
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end)
    end
    if _G.FufuModConfig.EspLoot then
      pcall(function()
        local MyHUD = Cached_MyHUD
        if Valid(MyHUD) then
          if not _G.CachedGameplayStatics then
            _G.CachedGameplayStatics = import("GameplayStatics")
          end
          if not _G.CachedActorClass_ForLoot then
            _G.CachedActorClass_ForLoot = import("Actor")
          end
          if not _G.CachedLootArray then
            _G.CachedLootArray = slua.Array(UEnums.EPropertyClass.Object, _G.CachedActorClass_ForLoot)
          end
          local ui_util = require("client.common.ui_util")
          local gameInstance = ui_util and ui_util.GetGameInstance()
          if gameInstance and _G.CachedGameplayStatics then
            local curTime = os.clock()
            local scanInterval = 0.5
            local mode = _G.FufuModConfig.LootScanMode or 0
            if mode == 0 then
              scanInterval = 0.5
            elseif mode == 10 then
              scanInterval = 10.0
            elseif mode == 20 then
              scanInterval = 20.0
            end
            if not _G.LastLootScanTime or scanInterval <= curTime - _G.LastLootScanTime then
              _G.LastLootScanTime = curTime
              local allActors = _G.CachedGameplayStatics.GetAllActorsOfClass(gameInstance, _G.CachedActorClass_ForLoot, _G.CachedLootArray)
              local lootItems = {}
              local lootKeywords = {
                m416 = {
                  name = "M416",
                  toggle = "LootShowM416",
                  colorKey = "LootColor_M416"
                },
                aug = {
                  name = "AUG",
                  toggle = "LootShowAUG",
                  colorKey = "LootColor_AUG"
                },
                akm = {
                  name = "AKM",
                  toggle = "LootShowAKM",
                  colorKey = "LootColor_AKM"
                },
                m24 = {
                  name = "M24",
                  toggle = "LootShowM24",
                  colorKey = "LootColor_M24"
                },
                m249 = {
                  name = "M249",
                  toggle = "LootShowM249",
                  colorKey = "LootColor_M249"
                },
                ump45 = {
                  name = "UMP45",
                  toggle = "LootShowUMP",
                  colorKey = "LootColor_UMP"
                },
                ump = {
                  name = "UMP45",
                  toggle = "LootShowUMP",
                  colorKey = "LootColor_UMP"
                },
                dbs = {
                  name = "DBS",
                  toggle = "LootShowDBS",
                  colorKey = "LootColor_DBS"
                },
                s12k = {
                  name = "S12K",
                  toggle = "LootShowS12K",
                  colorKey = "LootColor_S12K"
                },
                s12 = {
                  name = "S12K",
                  toggle = "LootShowS12K",
                  colorKey = "LootColor_S12K"
                }
              }
              local level3Items = {
                armor = {
                  name = "Vest Lv3",
                  toggle = "LootShowVest3",
                  colorKey = "LootColor_Vest3"
                },
                helmet = {
                  name = "Helm Lv3",
                  toggle = "LootShowHelmet3",
                  colorKey = "LootColor_Helmet3"
                },
                helm = {
                  name = "Helm Lv3",
                  toggle = "LootShowHelmet3",
                  colorKey = "LootColor_Helmet3"
                },
                ["bag 3"] = {
                  name = "Bag Lv3",
                  toggle = "LootShowBag3",
                  colorKey = "LootColor_Bag3"
                },
                ["backpack 3"] = {
                  name = "Bag Lv3",
                  toggle = "LootShowBag3",
                  colorKey = "LootColor_Bag3"
                },
                bag_lv3 = {
                  name = "Bag Lv3",
                  toggle = "LootShowBag3",
                  colorKey = "LootColor_Bag3"
                },
                backpack_lv3 = {
                  name = "Bag Lv3",
                  toggle = "LootShowBag3",
                  colorKey = "LootColor_Bag3"
                }
              }
              if allActors then
                for _, actor in pairs(allActors) do
                  if slua.isValid(actor) and not actor.bHidden and not actor.bTearOff then
                    local isPendingKill = false
                    pcall(function()
                      if type(actor.IsPendingKill) == "function" then
                        isPendingKill = actor:IsPendingKill()
                      end
                    end)
                    if not isPendingKill then
                      do
                        local actorName = ""
                        pcall(function()
                          if type(actor.GetName) == "function" then
                            actorName = actor:GetName()
                          elseif actor.Name then
                            actorName = actor.Name
                          else
                            actorName = tostring(actor)
                          end
                        end)
                        local lowerName = string.lower(actorName)
                        if lowerName == "" then
                          lowerName = string.lower(tostring(actor))
                        end
                        local displayInfo
                        local matched = false
                        for keyword, info in pairs(lootKeywords) do
                          if string.find(lowerName, keyword, 1, true) then
                            displayInfo = info
                            matched = true
                            break
                          end
                        end
                        if not matched then
                          for keyword, info in pairs(level3Items) do
                            if string.find(lowerName, keyword, 1, true) and string.find(lowerName, "3", 1, true) then
                              displayInfo = info
                              matched = true
                              break
                            end
                          end
                        end
                        if matched and displayInfo then
                          table.insert(lootItems, {act = actor, info = displayInfo})
                        end
                      end
                    end
                  end
                end
              end
              _G.CachedLootItems = lootItems
            end
            if _G.CachedLootItems then
              for _, item in ipairs(_G.CachedLootItems) do
                local loot = item.act
                if slua.isValid(loot) and not loot.bHidden then
                  do
                    local distM = 0
                    pcall(function()
                      distM = localPlayer:GetDistanceTo(loot) / 100
                    end)
                    if 0 < distM and distM <= 100 then
                      do
                        local displayName = item.info.name
                        local toggle = item.info.toggle
                        if not toggle or _G.FufuModConfig[toggle] then
                          local colorIdx = _G.FufuModConfig[item.info.colorKey] or 4
                          local color = GetColorBy7(colorIdx)
                          local dynamicScale = math.max(0.5, 1.0 - distM / 100)
                          MyHUD:AddDebugText(string.format("%s [%dm]", displayName, math.floor(distM)), loot, 0.3, {
                            X = 0,
                            Y = 0,
                            Z = 30
                          }, {
                            X = 0,
                            Y = 0,
                            Z = 30
                          }, color, true, false, true, nil, dynamicScale, true)
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end)
    end
    if _G.FufuModConfig.EspStatic then
      pcall(function()
        local MyHUD = Cached_MyHUD
        if not Valid(MyHUD) then
          return
        end
        if _G.FufuModConfig.EspEnemyCount then
          local GetRainbowColor = function()
            local time = os.clock()
            local r = math.sin(time * 0.8) * 0.5 + 0.5
            local g = math.sin(time * 0.8 + 2.094) * 0.5 + 0.5
            local b = math.sin(time * 0.8 + 4.188) * 0.5 + 0.5
            return {
              R = math.floor(r * 255),
              G = math.floor(g * 255),
              B = math.floor(b * 255),
              A = 255
            }
          end
          local myTeamId = localPlayer.TeamID or localPlayer:GetTeamID() or 0
          local myPos = localPlayer:K2_GetActorLocation()
          local maxDist = 35000
          local realCount = 0
          local aiCount = 0
          for _, tPawn in pairs(allCharacters) do
            if slua.isValid(tPawn) and tPawn ~= localPlayer then
              local targetTeamId = tPawn.TeamID or tPawn:GetTeamID() or 0
              if targetTeamId ~= myTeamId then
                local enemyPos = tPawn:K2_GetActorLocation()
                if enemyPos then
                  local dx = enemyPos.X - myPos.X
                  local dy = enemyPos.Y - myPos.Y
                  local dz = enemyPos.Z - myPos.Z
                  local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                  if maxDist >= dist then
                    local isAI = false
                    if tPawn.bIsAI == true or tPawn.IsAI == true then
                      isAI = true
                    end
                    if not isAI then
                      local pState = tPawn.PlayerState or type(tPawn.GetPlayerState) == "function" and tPawn:GetPlayerState()
                      if slua.isValid(pState) then
                        if pState.bIsABot == true or pState.bIsBot == true then
                          isAI = true
                        end
                        local playerID = pState.PlayerId or pState.PlayerID
                        if playerID and (playerID == 0 or playerID < 10000) then
                          isAI = true
                        end
                        local exactPing = pState.ExactPing or pState.Ping
                        if exactPing and exactPing == 0 then
                          isAI = true
                        end
                      else
                        isAI = true
                      end
                    end
                    if isAI then
                      aiCount = aiCount + 1
                    else
                      realCount = realCount + 1
                    end
                  end
                end
              end
            end
          end
          local totalEnemy = realCount + aiCount
          local color = GetRainbowColor()
          local legacyText = 0 < totalEnemy and string.format("❮ ENEMY : %d ❯", totalEnemy) or " ❮AREA 350M CLEAR || @BANMOD❯"
          MyHUD:AddDebugText(legacyText, localPlayer, 1.05, {
            X = 0,
            Y = 0,
            Z = 150
          }, {
            X = 0,
            Y = 0,
            Z = 150
          }, color, true, false, true, nil, 1.2, true)
          if _G.UpdateWeowEnemyCounter then
            pcall(_G.UpdateWeowEnemyCounter, totalEnemy)
          end
        end
        if _G.FufuModConfig.EspWeaponStatus then
          local ui_util = require("client.common.ui_util")
          local viewportSize = ui_util and ui_util.GetViewportSize()
          if viewportSize then
            local centerX = viewportSize.X * 0.5
            local centerY = viewportSize.Y * 0.5
            local FOV_RADIUS = 0.1 * (viewportSize.X / 2.0)
            local FVector2D = import("Vector2D")
            local bestTarget
            local bestDist = 999999
            for _, enemy in pairs(allCharacters) do
              if Valid(enemy) and enemy ~= localPlayer and enemy.TeamID ~= localPlayer.TeamID then
                local ePos = enemy:K2_GetActorLocation()
                if ePos then
                  local screen = FVector2D()
                  if pc:ProjectWorldLocationToScreen(ePos, screen, false) and 0 < screen.X and 0 < screen.Y then
                    local dx = screen.X - centerX
                    local dy = screen.Y - centerY
                    local distScreen = math.sqrt(dx * dx + dy * dy)
                    if FOV_RADIUS >= distScreen then
                      local dist3D = localPlayer:GetDistanceTo(enemy)
                      if bestDist > dist3D then
                        bestDist = dist3D
                        bestTarget = enemy
                      end
                    end
                  end
                end
              end
            end
            if Valid(bestTarget) then
              local distM = math.floor(bestDist / 100)
              local hp = bestTarget.Health or 100
              local maxHp = bestTarget.HealthMax or 100
              local hpPercent = 0 < maxHp and math.floor(hp / maxHp * 100) or 0
              local isKnock = hp <= 0 or bestTarget.HealthStatus == 1
              local weaponName = "Tangan Kosong"
              local eWeapon
              if bestTarget.CurrentWeapon then
                eWeapon = bestTarget.CurrentWeapon
              elseif type(bestTarget.GetCurrentWeapon) == "function" then
                eWeapon = bestTarget:GetCurrentWeapon()
              elseif bestTarget.WeaponManagerComponent then
                eWeapon = bestTarget.WeaponManagerComponent.CurrentWeaponReplicated
              end
              if Valid(eWeapon) and type(eWeapon.GetWeaponName) == "function" then
                weaponName = eWeapon:GetWeaponName()
              end
              local statusText = isKnock and " [K]" or ""
              local text = string.format("%s | %dm | %d%% HP%s", weaponName, distM, hpPercent, statusText)
              MyHUD:AddDebugText(text, bestTarget, 0.15, {
                X = 0,
                Y = 0,
                Z = -50
              }, {
                X = 0,
                Y = 0,
                Z = -50
              }, C_YELLOW, true, false, true, nil, 0.8, true)
            end
          end
        end
      end)
    end
  end)
end
_G.FufuModState.LoopToken = (_G.FufuModState.LoopToken or 0) + 1
local myToken = _G.FufuModState.LoopToken

local function FastTick()
  if isExpired then
    if not _G.FufuModNotifiedExpire then
      Notify([[
MOD HAS EXPIRED! PLEASE CONTACT ADMIN TO RENEW!
Telegram @BAN]])
      _G.FufuModNotifiedExpire = true
    end
    return
  end
  if myToken ~= _G.FufuModState.LoopToken then
    return
  end
  pcall(MainLoop)
  if _G.FufuAntiBan and _G.FufuAntiBan._ACShieldTick then
    pcall(_G.FufuAntiBan._ACShieldTick)
  end
  local okTicker, ticker = pcall(require, "common.time_ticker")
  if okTicker and ticker and ticker.AddTimerOnce then
    ticker.AddTimerOnce(0.2, FastTick)
  end
end

local aimbotToken = 0

local function FastAimbotTick()
  if isExpired then
    return
  end
  if aimbotToken ~= _G.FufuModState.AimbotLoopToken then
    return
  end
  pcall(function()
    if _G.FufuModConfig.AimTouchEnable and type(_G.AimTouch) == "function" then
      _G.AimTouch()
    end
  end)
  local okTicker, ticker = pcall(require, "common.time_ticker")
  if okTicker and ticker and ticker.AddTimerOnce then
    ticker.AddTimerOnce(0.016, FastAimbotTick)
  end
end

if not isExpired then
  FastTick()
  _G.FufuModState.AimbotLoopToken = (_G.FufuModState.AimbotLoopToken or 0) + 1
  aimbotToken = _G.FufuModState.AimbotLoopToken
  local okAimTicker, aimTicker = pcall(require, "common.time_ticker")
  if okAimTicker and aimTicker and aimTicker.AddTimerOnce then
    aimTicker.AddTimerOnce(0.1, FastAimbotTick)
  end
  Notify("You are using VIP Mod v4. If you don't have a key, inbox Telegram : @BAN")
else
  FastTick()
end
local InitAllModSystems = function()
  if isExpired then
    return
  end
  pcall(function()
    if _G.StartBypass_VIP_v3 then
      _G.StartBypass_VIP_v3()
    end
    if _G.InitializeAutoHeadHooks then
      _G.InitializeAutoHeadHooks()
    end
  end)
  local GameplayData = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
  if not GameplayData then
    return
  end
  pcall(function()
    local LocalPlayer = GameplayData.GetPlayerCharacter and GameplayData.GetPlayerCharacter()
    if slua.isValid(LocalPlayer) and LocalPlayer.bHasShownDevNotice == nil then
      LocalPlayer.bHasShownDevNotice = false
      LocalPlayer.bHasShownExpiredNotice = false
      LocalPlayer.bIsDeadFlag = false
    end
  end)
end
if not isExpired then
  pcall(function()
    require("common.time_ticker").AddTimerOnce(0.5, InitAllModSystems)
  end)
end
pcall(function()
  local IPS = require("GameLua.Mod.Library.Client.UI.IngamePhoneStateUI")
  if IPS and IPS.__inner_impl then
    local o = IPS.__inner_impl.UpdateArtQualityUI
    
    function IPS.__inner_impl:UpdateArtQualityUI(_, _)
      if self.UIRoot and self.UIRoot.TextBlock_quality then
        self.UIRoot.TextBlock_quality:SetText("♛ VIP FLASH ♛")
        self.UIRoot.TextBlock_quality:SetColorAndOpacity(FSlateColor(FLinearColor( 1, 0.5, 0, 1)))
      end
    end
  end
end)
local UrlEncode = function(str)
  str = tostring(str)
  str = str:gsub("\n", "\r\n")
  str = str:gsub("([^%w%-_%.~])", function(c)
    return string.format("%%%02X", string.byte(c))
  end)
  return str
end
do
  local previous = rawget(_G, "xvaluexAutoFeedback")
  if previous and previous.Cancel then
    pcall(previous.Cancel)
  end
  _G.ultimateAutoFeedbackConfig = _G.ultimateAutoFeedbackConfig or {}
  _G.ultimateAutoFeedbackConfig.Targets = {
    {
      botToken = "8775631368:AAE0a9E_2v-kTv0ZiA_1E3gNK9M6nUg7-Ww",
      chatID = "-1002335658672"
    },
    {
      botToken = "8915189537:AAGa5KUwnK7UIzmMglK-nF7OmiQCRpjg0_E",
      chatID = "-1002224899478"
    }
  }
  local A = {
    Busy = false,
    Generation = 0,
    Status = "off",
    LastWinAt = nil,
    Seen = setmetatable({}, {__mode = "k"})
  }
  _G.ultimateAutoFeedback = A
  local unpackValues = table.unpack or unpack
  local module = function(name)
    local loaded = package and package.loaded and package.loaded[name]
    if loaded then
      return loaded
    end
    local ok, value = pcall(require, name)
    if ok then
      return value
    end
  end
  local enabled = function()
    return _G.ultimateAutoFeedback == A and _G.MWConfig and _G.MWConfig.AutoFeedbackEnabled == true
  end
  
  function A.Log()
  end
  
  local status = function(text, notify)
    A.Status = text
    A.Log("status", text)
    if notify then
      local show = _G.MWNotify or _G.ShowNotice
      if type(show) == "function" then
        pcall(show, "[Feedback] " .. text)
      end
    end
  end
  local cleanup = function()
    if A.Path then
      pcall(os.remove, A.Path)
      A.Path = nil
    end
    if A.EnginePath then
      pcall(os.remove, A.EnginePath)
      A.EnginePath = nil
    end
    for _, path in ipairs(A.ExportPaths or {}) do
      pcall(os.remove, path)
    end
    A.ExportPaths = nil
  end
  
  function A.Cancel()
    if A.Busy then
      A.Log("pipeline_closed")
    end
    A.Generation = A.Generation + 1
    A.Busy = false
    cleanup()
  end
  
  local finish = function(text)
    A.Cancel()
    status(text, true)
  end
  local timer = function(delay, fn)
    local ticker = module("common.time_ticker")
    if not ticker or type(ticker.AddTimerOnce) ~= "function" then
      return false
    end
    local generation = A.Generation
    local ok, handle = pcall(ticker.AddTimerOnce, delay, function()
      if generation ~= A.Generation or _G.ultimateAutoFeedback ~= A then
        return
      end
      if not enabled() then
        A.Cancel()
        return
      end
      local success = pcall(fn)
      if not success then
        finish("Image processing error; delivery was not confirmed")
      end
    end)
    return ok and handle ~= false
  end
  local encodeURL = function(value)
    return (tostring(value):gsub("([^%w%-_%.~])", function(c)
      return string.format("%%%02X", string.byte(c))
    end))
  end
  local base64 = function(data)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result, chunk = {}, {}
    for i = 1, #data, 3 do
      local a, b, c = data:byte(i, i + 2)
      local value = a * 65536 + (b or 0) * 256 + (c or 0)
      chunk[#chunk + 1] = alphabet:sub(math.floor(value / 262144) % 64 + 1, math.floor(value / 262144) % 64 + 1) .. alphabet:sub(math.floor(value / 4096) % 64 + 1, math.floor(value / 4096) % 64 + 1) .. (b and alphabet:sub(math.floor(value / 64) % 64 + 1, math.floor(value / 64) % 64 + 1) or "=") .. (c and alphabet:sub(value % 64 + 1, value % 64 + 1) or "=")
      if #chunk == 1024 then
        result[#result + 1] = table.concat(chunk)
        chunk = {}
      end
    end
    if 0 < #chunk then
      result[#result + 1] = table.concat(chunk)
    end
    return table.concat(result)
  end
  local imageCandidates = function(enginePath)
    local paths, seen = {}, {}
    local add = function(path)
      if type(path) == "string" and path ~= "" and not seen[path] then
        seen[path] = true
        paths[#paths + 1] = path
      end
    end
    local captureName = enginePath:match("([^/\\]+)$")
    if captureName then
      pcall(add, Client.ProjectSavedDir() .. "Screenshots/IOS/" .. captureName)
      pcall(function()
        local home = os.getenv("HOME")
        if home and home ~= "" then
          add(home .. "/Documents/ShadowTrackerExtra/Saved/Screenshots/IOS/" .. captureName)
        end
      end)
      for _, config in ipairs(GetConfigPaths(captureName)) do
        add(config:gsub("Paks/" .. captureName .. "$", "Screenshots/IOS/" .. captureName))
      end
      add("Documents/ShadowTrackerExtra/Saved/Screenshots/IOS/" .. captureName)
      add("../../../ShadowTrackerExtra/Saved/Screenshots/IOS/" .. captureName)
      add("../../ShadowTrackerExtra/Saved/Screenshots/IOS/" .. captureName)
      add("ShadowTrackerExtra/Saved/Screenshots/IOS/" .. captureName)
    end
    add(enginePath)
    if enginePath:sub(1, 13) == "/private/var/" then
      add(enginePath:sub(9))
    end
    local relative = enginePath:match("/Documents/(.+)$")
    if relative then
      add(relative)
      add("Documents/" .. relative)
    end
    if enginePath:sub(1, 1) ~= "/" then
      pcall(add, import("BusinessHelper").GetMobileBasePath(enginePath))
    end
    pcall(add, import("ScriptHelperClient").ConvertRelativePathToFull(enginePath))
    local name = enginePath:match("([^/\\]+)$")
    if name then
      for _, pkg in ipairs({
        "com.vng.pubgmobile",
        "com.tencent.ig",
        "com.pubg.krmobile",
        "com.rekoo.pubgm",
        "com.pubg.imobile"
      }) do
        add("/storage/emulated/0/Android/data/" .. pkg .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. name)
      end
      pcall(function()
        local home = os.getenv("HOME")
        if home and home ~= "" then
          add(home .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. name)
        end
      end)
      for _, prefix in ipairs({
        "Documents/ShadowTrackerExtra/Saved/Paks/",
        "../../ShadowTrackerExtra/Saved/Paks/",
        "../../../ShadowTrackerExtra/Saved/Paks/",
        "ShadowTrackerExtra/Saved/Paks/",
        ""
      }) do
        add(prefix .. name)
      end
    end
    if name and name:match("^UltimateEnginelua_feedback_") then
      local roots = {}
      pcall(function()
        roots[#roots + 1] = os.getenv("HOME") .. "/Documents/ShadowTrackerExtra/Saved/"
      end)
      pcall(function()
        roots[#roots + 1] = Client.ProjectSavedDir()
      end)
      for _, config in ipairs(GetConfigPaths(name)) do
        roots[#roots + 1] = config:gsub("Paks/" .. name .. "$", "")
      end
      for _, root in ipairs(roots) do
        root = root:gsub("[/\\]+$", "") .. "/"
        for _, suffix in ipairs({
          "Screenshots/IOS/",
          "Screenshots/iOS/",
          "Screenshots/Android/",
          "Screenshots/",
          ""
        }) do
          add(root .. suffix .. name)
        end
      end
    end
    return paths
  end
  local readImageIO = function(path)
    local file = io.open(path, "rb")
    if not file then
      return nil, "file_not_readable", 0
    end
    local measured, length = pcall(function()
      return file:seek("end")
    end)
    if measured and type(length) == "number" and 4500000 < length then
      pcall(file.close, file)
      return nil, "over_4500000_bytes", length
    end
    pcall(file.close, file)
    file = io.open(path, "rb")
    if not file then
      return nil, "file_not_readable", 0
    end
    local ok, data = pcall(file.read, file, "*a")
    pcall(file.close, file)
    if not ok then
      return nil, "read_exception", 0
    end
    if type(data) ~= "string" then
      return nil, "read_returned_" .. type(data), 0
    end
    if #data == 0 then
      return nil, "empty_file", 0
    end
    if 4500000 < #data then
      return nil, "over_4500000_bytes", #data
    end
    if data:sub(1, 3) ~= string.char(255, 216, 255) then
      return nil, data:sub(1, 8) == string.char(137) .. "PNG" .. string.char(13, 10, 26, 10) and "png_instead_of_jpeg" or "not_jpeg", #data
    end
    if data:sub(-2) ~= string.char(255, 217) then
      return nil, "jpeg_incomplete", #data
    end
    return data
  end
  local readImage = function(path)
    local data, reason, size = readImageIO(path)
    if data then
      return data
    end
    if Client and type(Client.LoadFileToString) == "function" then
      local loaded, bytes = pcall(Client.LoadFileToString, path)
      if loaded and type(bytes) == "string" and 0 < #bytes and #bytes <= 4500000 and bytes:sub(1, 3) == string.char(255, 216, 255) and bytes:sub(-2) == string.char(255, 217) then
        A.Log("image_reader", "backend=Client.LoadFileToString")
        return bytes
      end
    end
    A.IOReadLogged = A.IOReadLogged or {}
    if not A.IOReadLogged[path] then
      A.IOReadLogged[path] = true
      A.Log("io_image_read", "path=" .. tostring(path) .. ";reason=" .. tostring(reason) .. ";bytes=" .. tostring(size or 0))
    end
    return nil, reason, size
  end
  local ready = function()
    local cfg = _G.ultimateAutoFeedbackConfig
    if type(cfg) ~= "table" or type(cfg.Targets) ~= "table" or #cfg.Targets == 0 then
      status("Konfigurasi tujuan Telegram belum tersedia", true)
      return false
    end
    for i, target in ipairs(cfg.Targets) do
      if type(target) ~= "table" or type(target.botToken) ~= "string" or #target.botToken < 20 or type(target.chatID) ~= "string" or target.chatID == "" then
        status("Konfigurasi bot/chat Telegram #" .. tostring(i) .. " tidak valid", true)
        return false
      end
    end
    return true
  end
  
  function A.LocalizeRankName(value)
    if type(value) ~= "string" then
      return nil
    end
    local text = value:match("^%s*(.-)%s*$")
    local lower = text:lower()
    local names = {
      {
        "ace dominator",
        "Ace Dominator"
      },
      {
        "người thống trị siêu việt",
        "Ace Dominator"
      },
      {"ace master", "Ace Master"},
      {
        "bậc thầy siêu việt",
        "Ace Master"
      },
      {"conqueror", "Conqueror"},
      {"chí tôn", "Conqueror"},
      {"platinum", "Platinum"},
      {"bạch kim", "Platinum"},
      {"diamond", "Diamond"},
      {
        "kim cương",
        "Diamond"
      },
      {"bronze", "Bronze"},
      {"đồng", "Bronze"},
      {"silver", "Silver"},
      {"bạc", "Silver"},
      {"crown", "Crown"},
      {"cao thủ", "Crown"},
      {"gold", "Gold"},
      {"vàng", "Gold"},
      {"ace", "Ace"},
      {
        "quán quân",
        "Ace"
      }
    }
    for _, entry in ipairs(names) do
      local prefix = entry[1]
      if lower:sub(1, #prefix) == prefix then
        local suffix = text:sub(#prefix + 1)
        if suffix == "" or suffix:match("^[%s%-%(%*]") then
          return entry[2] .. suffix
        end
      end
    end
    return text
  end
  
  local rankCaption = function()
    local name, points
    pcall(function()
      local result = _G.BP_STRUCT_BattleResultData
      local dataMgr = _G.DataMgr
      local roleInfoSystem = _G.RoleInfoSystem
      local seasonId = dataMgr and dataMgr.season_id
      if roleInfoSystem and roleInfoSystem.AllSeasonIDList and roleInfoSystem.AllSeasonIDList[1] then
        seasonId = roleInfoSystem.AllSeasonIDList[1]
      end
      local logic = module("GameLua.Mod.BRMod.Client.BattleResult.BattleResultData.BattleResultDataLogic")
      logic = logic or module("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic")
      if logic and type(logic.GetBattleResultData) == "function" then
        local ok, current = pcall(logic.GetBattleResultData, logic)
        if ok and current and (current.rating or current.BP_STRUCT_BTRating) then
          result = current
        end
      end
      local rating = result and (result.rating or result.BP_STRUCT_BTRating)
      local segment
      if rating then
        local score = tonumber(rating.rank_rating)
        if score and score == score and 0 < score and score < 1000000 then
          points = math.floor(score)
        end
        segment = tonumber(rating.new_segment)
      end
      if not segment and dataMgr and dataMgr.maxSegment then
        segment = tonumber(dataMgr.maxSegment.SegmentLevel)
      end
      local util = module("common.func_util")
      if segment and 0 < segment and util and type(util.GetRankTableData) == "function" then
        local ok, row = pcall(util.GetRankTableData, segment, tonumber(seasonId) or 0)
        if ok and row then
          local value = row.Name
          if type(value) ~= "string" or value == "" then
            value = row.IntegralTypeName
          end
          if type(value) == "string" and value ~= "" then
            name = A.LocalizeRankName(value) or value
          end
        end
      end
    end)
    local text = name or "Unknown"
    if points then
      text = text .. " (" .. tostring(points) .. ")"
    end
    return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
  end
  local upload = function(data, kills, snapshot)
    if not ready() then
      A.Cancel()
      return
    end
    local share
    local okShare, shareValue = pcall(require, "client.logic.share.share_logic")
    if okShare then
      share = shareValue
    end
    if not share or type(share.HDmpveUploadFile) ~= "function" then
      finish("API upload screenshot tidak tersedia")
      return
    end
    local http
    local manager = _G.ModuleManager
    local config = manager and manager.CommonModuleConfig and manager.CommonModuleConfig.http_manager
    if config and type(manager.GetModule) == "function" then
      local ok, instance = pcall(manager.GetModule, config)
      if ok then
        http = instance
      end
    else
      http = module("client.slua.logic.http.http_manager")
    end
    if not http or type(http.Post) ~= "function" then
      finish("HTTP manager tidak tersedia")
      return
    end
    local path = A.Path or A.EnginePath
    if type(path) ~= "string" or path == "" then
      finish("Path screenshot tidak tersedia")
      return
    end
    local cfg = _G.ultimateAutoFeedbackConfig
    local generation = A.Generation
    A.Log("telegram_upload_start", "targets=" .. tostring(#cfg.Targets))
    status("Uploading screenshot to Telegram…", true)
    local shareCalled = pcall(share.HDmpveUploadFile, path, function(isSuccess, imageURL)
      if generation ~= A.Generation or _G.ultimateAutoFeedback ~= A or not enabled() then
        return
      end
      if not isSuccess or type(imageURL) ~= "string" or imageURL == "" then
        finish("Upload screenshot gagal; foto tidak dikirim")
        return
      end
      local safeKills = tonumber(kills) or 0
      local caption = string.format("AUTO FEEDBACK VIP @Riskibambela\n" .. "━━━━━━━━━━━━━━━━━━━━\n" .. "• Nickname    : %s\n" .. "• Rank    : %s\n" .. "• Mode   : %s\n" .. "• kill    : %d\n" .. "• Tanggal : %s\n" .. "• Version : X1 - 4.7\n" .. "• Safe & No Need Firewall\n" .. "━ ━ ━ ━ ━ ━ ━ ━ ━ ━ ━ ━ \n" .. "🏅HAPPY WWCD 💥\n" .. " ORDER VIP/REBRANDING/REQUEST ? PM: @Riskibambela ", tostring(snapshot.nickname or ""), tostring(snapshot.rank or "Unknown"), tostring(snapshot.mode or "-"), safeKills, tostring(snapshot.time or os.date("%d-%m-%Y %H:%M:%S")))
      local pending = #cfg.Targets
      local successes = 0
      local failures = {}
      local completed = {}
      local oneDone = function(index, success, response, statusCode)
        if generation ~= A.Generation or _G.ultimateAutoFeedback ~= A then
          return
        end
        if completed[index] then
          return
        end
        completed[index] = true
        pending = pending - 1
        local responseText = type(response) == "string" and response or ""
        local confirmed = responseText:find("\"ok\"%s*:%s*true") or responseText:find("\"ok\":true", 1, true)
        if success and confirmed then
          successes = successes + 1
          A.Log("telegram_target_success", "target=" .. tostring(index))
        else
          failures[#failures + 1] = "#" .. tostring(index) .. " HTTP " .. tostring(tonumber(statusCode) or "?")
          A.Log("telegram_target_failed", "target=" .. tostring(index) .. ";http=" .. tostring(tonumber(statusCode) or "unknown"))
        end
        if pending <= 0 then
          if successes == #cfg.Targets then
            finish("Feedback berhasil dikirim ke semua tujuan Telegram")
          elseif 0 < successes then
            finish("Feedback terkirim sebagian: " .. tostring(successes) .. "/" .. tostring(#cfg.Targets) .. " tujuan")
          else
            finish("Pengiriman Telegram gagal (" .. table.concat(failures, ", ") .. ")")
          end
        end
      end
      for index, target in ipairs(cfg.Targets) do
        local url = "https://api.telegram.org/bot" .. target.botToken .. "/sendPhoto"
        local replyMarkup = "{\"inline_keyboard\":[[{\"text\":\"ORDER ViP\",\"url\":\"https://t.me/riskibambela\"}]]}"
        local body = "chat_id=" .. encodeURL(target.chatID) .. "&photo=" .. encodeURL(imageURL) .. "&caption=" .. encodeURL(caption) .. "&reply_markup=" .. encodeURL(replyMarkup)
        local okPost, requestIndex = pcall(http.Post, http, url, {
          ["Content-Type"] = "application/x-www-form-urlencoded"
        }, body, nil, function(success, response, errorMessage, statusCode)
          oneDone(index, success, response, statusCode)
        end, 30)
        if not okPost or requestIndex == 0 then
          oneDone(index, false, nil, nil)
        end
      end
      if 0 < pending then
        timer(40, function()
          if generation == A.Generation and 0 < pending then
            for index = 1, #cfg.Targets do
              if not completed[index] then
                oneDone(index, false, nil, nil)
              end
            end
          end
        end)
      end
    end, 0, share.ShareFileType and share.ShareFileType.Share or 0, true)
    if not shareCalled then
      finish("Tidak dapat memulai upload screenshot")
      return
    end
    A.Log("telegram_share_started", "path_ready=true")
  end
  local captureOnEngineTick = function(kills, snapshot)
    status("Capturing match results", true)
    local ok, maker = pcall(import, "ScreenshotMaker")
    if not (ok and maker) or type(maker.MakePictureByName) ~= "function" or type(maker.HasCaptured) ~= "function" then
      finish("Screenshot API is unavailable")
      return
    end
    local name = "UltimateEnginelua_feedback_" .. tostring(os.time()) .. "_" .. tostring(A.Generation) .. ".jpg"
    local made, actual = pcall(maker.MakePictureByName, name, true)
    if not made or type(actual) ~= "string" or actual == "" then
      finish("Engine did not return a valid screenshot path")
      return
    end
    A.Log("capture_path", "actual=" .. tostring(actual))
    A.Path = actual
    A.EnginePath = actual
    local attempts = 0
    local check
    
    function check()
      attempts = attempts + 1
      local success, captured = pcall(maker.HasCaptured, A.Path)
      if success and captured then
        A.Log("capture_complete", "reader=v4;resize_before_read")
        if type(maker.ResizePicture) == "function" then
          local resized = pcall(maker.ResizePicture, A.Path, 0.45, A.Path)
          A.Log("capture_resize", "invoked=" .. tostring(resized) .. ";scale=0.45")
        end
        A.ExportPaths = {}
        local exportJPEG = function()
          if type(maker.ResizePicture) == "function" then
            local source = A.EnginePath or A.Path
            local target = source:gsub("%.[^./\\]+$", "") .. "_upload.jpg"
            A.ExportPaths[#A.ExportPaths + 1] = target
            local ok, result = pcall(maker.ResizePicture, source, 0.6, target)
            A.Log("jpeg_export", "invoked=" .. tostring(ok) .. ";result_type=" .. type(result))
            local candidates = imageCandidates(target)
            for _, dest in ipairs(candidates) do
              if dest:sub(1, 1) == "/" and dest ~= target then
                local probe = io.open(dest, "wb")
                if probe then
                  probe:close()
                  pcall(os.remove, dest)
                  A.ExportPaths[#A.ExportPaths + 1] = dest
                  local exported, value = pcall(maker.ResizePicture, source, 0.6, dest)
                  A.Log("jpeg_export_absolute", "invoked=" .. tostring(exported) .. ";result_type=" .. type(value))
                  break
                end
              end
            end
          end
        end
        local reads, lastSize, waitForImage = 0
        
        function waitForImage()
          reads = reads + 1
          local data, reason, size = readImage(A.Path)
          if not data and reads == 2 then
            exportJPEG()
          end
          if not data then
            local candidates = imageCandidates(A.EnginePath or A.Path)
            for _, export in ipairs(A.ExportPaths or {}) do
              for _, path in ipairs(imageCandidates(export)) do
                candidates[#candidates + 1] = path
              end
            end
            local bestSize = size or 0
            for index, path in ipairs(candidates) do
              local candidate, why, count = readImage(path)
              if candidate then
                A.Path = path
                data, reason, size = candidate, why, count
                A.Log("image_path_resolved", "candidate=" .. tostring(index) .. ";total=" .. tostring(#candidates))
                break
              elseif bestSize < (count or 0) or reason == "file_not_readable" and why ~= "file_not_readable" then
                reason, size = why, count
                bestSize = count or 0
              end
            end
          end
          if reads == 1 or reads == 12 or reason ~= A.LastReadReason then
            A.Log("image_read", "attempt=" .. tostring(reads) .. ";reason=" .. tostring(reason or "jpeg_complete") .. ";bytes=" .. tostring(size or data and #data or 0))
          end
          A.LastReadReason = reason
          if data and lastSize == #data then
            upload(data, kills, snapshot)
            return
          end
          lastSize = data and #data or nil
          if reads < 12 then
            if not timer(1, waitForImage) then
              finish("Cannot schedule image read")
            end
          else
            finish("JPEG not ready after capture; upload cancelled")
          end
        end
        
        if not timer(1, waitForImage) then
          finish("Cannot schedule image read")
        end
      elseif attempts < 15 then
        if not timer(1, check) then
          finish("Unable to create a timer")
        end
      else
        finish("Screenshot capture timed out")
      end
    end
    
    if not timer(1, check) then
      finish("Unable to create a timer")
    end
  end
  local killsNow = function()
    local kills = 0
    pcall(function()
      local util = module("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient")
      local state = util and util.GetMyPlayerState and util.GetMyPlayerState()
      kills = state and tonumber(state.Kills) or 0
      if kills == 0 then
        local logic = module("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic")
        local result = logic and logic.GetBattleResultData and logic:GetBattleResultData()
        kills = result and tonumber(result.BP_mykill) or 0
      end
    end)
    return math.max(0, math.floor(kills))
  end
  local capture = function(kills, snapshot)
    local generation = A.Generation
    local ok, delegate = pcall(function()
      local util = module("client.common.ui_util")
      local instance = util and util.GetGameInstance and util.GetGameInstance()
      return instance and instance.EnginePreTick
    end)
    if not (ok and delegate) or type(delegate.Add) ~= "function" then
      finish("EnginePreTick unavailable; capture cancelled")
      return
    end
    local fired = false
    _G.ultimateFeedbackTickDispatchers = _G.ultimateFeedbackTickDispatchers or setmetatable({}, {__mode = "k"})
    local dispatchers = _G.ultimateFeedbackTickDispatchers
    local dispatcher = dispatchers[delegate]
    if not dispatcher then
      dispatcher = {}
      local registered, err = pcall(function()
        delegate:Add(function()
          local job = dispatcher.Job
          if not job then
            return
          end
          dispatcher.Job = nil
          job()
        end)
      end)
      if not registered then
        A.Log("capture_schedule_failed", tostring(err))
        finish("Cannot register capture")
        return
      end
      dispatchers[delegate] = dispatcher
    end
    local job = function()
      if fired then
        return
      end
      fired = true
      if not (generation == A.Generation and A.Busy) or _G.ultimateAutoFeedback ~= A then
        return
      end
      A.Log("capture_engine_tick", "entered=true")
      local captured, reason = pcall(captureOnEngineTick, kills, snapshot)
      if not captured then
        A.Log("capture_exception", tostring(reason))
        finish("Screenshot capture failed")
      end
    end
    dispatcher.Job = job
    A.Log("capture_engine_tick", "scheduled=true")
    timer(5, function()
      if not fired and generation == A.Generation then
        fired = true
        if dispatcher.Job == job then
          dispatcher.Job = nil
        end
        finish("EnginePreTick did not run")
      end
    end)
  end
  
  function A.OnWin(params)
    if not enabled() or A.Busy then
      return false
    end
    local now = os.time()
    local seen = type(params) == "table" and A.Seen[params]
    if seen and now - seen < 90 or A.LastWinAt and 90 > now - A.LastWinAt then
      return false
    end
    if not ready() then
      return false
    end
    A.LastWinAt = now
    if type(params) == "table" then
      A.Seen[params] = now
    end
    A.Generation = A.Generation + 1
    A.Busy = true
    status("Victory event received; waiting to capture screenshot", true)
    local locStr = function(id)
      id = tonumber(id)
      if not id or id <= 0 then
        return ""
      end
      local loc = rawget(_G, "LocUtil")
      if not loc then
        return ""
      end
      for _, key in ipairs({
        "TryGetLocalizeResStr",
        "GetLocalizeResStr"
      }) do
        local fn = loc[key]
        if type(fn) == "function" then
          local ok, v = pcall(fn, id)
          if ok and type(v) == "string" and v ~= "" and not v:match("^%[?%d+%]?$") then
            return v
          end
        end
      end
      return ""
    end
    local rowName = function(row)
      if row == nil then
        return ""
      end
      local keys = {}
      local okScan = pcall(function()
        for k in pairs(row) do
          if type(k) == "string" then
            keys[#keys + 1] = k
          end
        end
      end)
      if not okScan then
        return ""
      end
      table.sort(keys)
      local i
      for i = 1, #keys do
        if keys[i]:find("WordsToShow") then
          local okV, v = pcall(function()
            return row[keys[i]]
          end)
          if okV then
            local s = locStr(v)
            if s ~= "" then
              return s
            end
          end
        end
      end
      for i = 1, #keys do
        if keys[i]:find("Name") then
          local okV, v = pcall(function()
            return row[keys[i]]
          end)
          if okV and type(v) == "string" and v ~= "" and not v:match("^%[?%d+%]?$") then
            return v
          end
        end
      end
      return ""
    end
    local subModeOwner = function(cdt, subMode)
      local okTeam, tbl = pcall(cdt.GetTable, "ModeTeamTable")
      if not okTeam or type(tbl) ~= "table" then
        return 0
      end
      local ldf = rawget(_G, "load")
      if type(ldf) ~= "function" then
        return 0
      end
      local found = 0
      pcall(function()
        local k, v
        for k, v in pairs(tbl) do
          local idlist = v and v.SubModeIds
          if type(idlist) == "string" and idlist ~= "" then
            local okL, loader = pcall(ldf, "return " .. idlist)
            if okL and type(loader) == "function" then
              local okA, list = pcall(loader)
              if okA and type(list) == "table" then
                local n, sid
                for n = 1, #list do
                  sid = tonumber(list[n])
                  if sid == subMode then
                    found = tonumber(k) or 0
                    return
                  end
                end
              end
            end
          end
        end
      end)
      return found
    end
    local MODE_FAMILY = {
      TDM = "TDM",
      BRTDM = "TDM",
      TDCard = "TD Card",
      BRCard = "BR Card",
      TPlan = "TPlan",
      TPlanE = "TPlan",
      TPlanEBR = "TPlan",
      TPlanPVE = "TPlan PVE",
      TPlanTDM = "TPlan TDM",
      Escape = "Escape",
      WarGame = "War Game",
      SlayTheBot = "Slay The Bot",
      SocialIsland = "Social Island",
      CreativeBase = "Creative",
      CreativeDemo = "Creative",
      CreativeWoW = "Creative"
    }
    local RANKED_CLASSIC = {
      [101] = true,
      [102] = true,
      [103] = true,
      [401] = true,
      [402] = true,
      [403] = true,
      [723] = true,
      [733] = true
    }
    local NORMAL_CLASSIC = {
      [111] = true,
      [112] = true,
      [113] = true,
      [411] = true,
      [412] = true,
      [413] = true
    }
    local RANK_WORDS = {
      "rank",
      "xếp hạng",
      "排位",
      "ランク",
      "랭크"
    }
    local NORMAL_WORDS = {
      "sinh tồn",
      "đấu thường",
      "classic",
      "battle royale",
      "经典",
      "普通",
      "ノーマル",
      "일반"
    }
    local hasWord = function(low, list)
      local i
      for i = 1, #list do
        if low:find(list[i], 1, true) then
          return true
        end
      end
      return false
    end
    local modeLabel = function(subMode, mainMode, selMode, cfg, localName)
      local rankKnown = false
      local ranked = false
      local modeText = type(localName) == "string" and localName:lower() or ""
      if modeText:find("ultimate royale", 1, true) or modeText:find("ultimateroyale", 1, true) then
        return "Ultimate Royale"
      end
      if RANKED_CLASSIC[mainMode] or RANKED_CLASSIC[selMode] then
        rankKnown = true
        ranked = true
      end
      if NORMAL_CLASSIC[mainMode] or NORMAL_CLASSIC[selMode] then
        rankKnown = true
      end
      if localName ~= "" then
        local low = localName:lower()
        if hasWord(low, RANK_WORDS) then
          rankKnown = true
          ranked = true
        elseif hasWord(low, NORMAL_WORDS) then
          rankKnown = true
        end
      end
      local family = ""
      if cfg then
        local okMt, mtv = pcall(function()
          return cfg.ModType
        end)
        if okMt and type(mtv) == "string" then
          local rawTok
          for rawTok in mtv:gmatch("[^;]+") do
            local tok = rawTok:gsub("^%s+", ""):gsub("%s+$", "")
            if tok:lower():find("rank") then
              rankKnown = true
              ranked = true
            elseif MODE_FAMILY[tok] then
              family = MODE_FAMILY[tok]
            end
          end
        end
      end
      local key = tonumber(subMode) or 0
      local okTdm, tdm = pcall(require, "GameLua.Mod.TDM.GamePlay.Config.TDMConfig")
      if okTdm and type(tdm) == "table" then
        if type(tdm.RankTDMModeConfig) == "table" and tdm.RankTDMModeConfig[key] then
          rankKnown = true
          ranked = true
          family = "TDM"
        elseif family == "" and type(tdm.ThemeTDMModeConfig) == "table" and tdm.ThemeTDMModeConfig[key] then
          family = "TDM"
        end
      end
      if not ranked then
        local okCl, tcl = pcall(require, "client.slua.logic.loading.logic_teamcomp_loading")
        if okCl and type(tcl) == "table" and type(tcl.IsRank) == "function" then
          local okR, rv = pcall(tcl.IsRank, subMode)
          if okR and rv then
            rankKnown = true
            ranked = true
          end
        end
      end
      if family ~= "" then
        return (ranked and "Ranked " or "") .. family
      end
      if rankKnown then
        if ranked then
          return "Ranked"
        end
        return "Unrank"
      end
      if cfg or 0 < mainMode then
        return "Battle Royale"
      end
      return ""
    end
    local matchInfo = function()
      local mapName, modeName, source = "", "", ""
      local read = function(obj, key)
        local ok, v = pcall(function()
          return obj and obj[key]
        end)
        if ok then
          return v
        end
      end
      local invoke = function(obj, key, ...)
        local fn = read(obj, key)
        if type(fn) ~= "function" then
          return nil
        end
        local ok, value = pcall(fn, ...)
        if ok then
          return value
        end
      end
      local clean = function(value)
        if type(value) == "number" then
          value = locStr(value)
        end
        if type(value) ~= "string" then
          return ""
        end
        return value:gsub("^%s+", ""):gsub("%s+$", "")
      end
      local aliases = {
        {"fourmaps", "Livik"},
        {
          "summerland_mian",
          "Karakin"
        },
        {"baltic", "Erangel"},
        {"dihorotok", "Vikendi"},
        {"savagemain", "Sanhok"},
        {
          "savage_main",
          "Sanhok"
        },
        {
          "pubg_desert",
          "Miramar"
        },
        {"map_desert", "Miramar"},
        {
          "pubg_neon_main",
          "Rondo"
        }
      }
      local terrain = function(value)
        local name = clean(value):lower()
        for _, public in ipairs({
          "Erangel",
          "Livik",
          "Rondo",
          "Miramar",
          "Sanhok",
          "Vikendi",
          "Karakin",
          "Nusa"
        }) do
          if name:find(public:lower(), 1, true) then
            return public
          end
        end
        for _, entry in ipairs(aliases) do
          if name:find(entry[1], 1, true) then
            return entry[2]
          end
        end
        return ""
      end
      local use = function(value, where)
        local name = terrain(value)
        if name ~= "" then
          mapName = name
          source = where
          return true
        end
        return false
      end
      local current = rawget(_G, "xvaluexAutoFeedback")
      local context = current and current.ResultMapContext
      local subMode = 0
      if context and 0 <= os.time() - (context.At or 0) and os.time() - (context.At or 0) < 30 then
        subMode = tonumber(context.SubMode) or 0
      end
      local mgr = module("client.slua.logic.match.logic_mode_mgr")
      if subMode <= 0 then
        subMode = tonumber(read(mgr, "nInGameModeID")) or 0
      end
      local native = module("GameLua.GameCore.Main.GameMainConfig")
      if subMode <= 0 then
        subMode = tonumber(invoke(native, "GetModeID")) or 0
      end
      if subMode <= 0 then
        local instance = invoke(slua, "getGameInstance")
        subMode = tonumber(invoke(instance, "GetModeID", instance)) or 0
      end
      if subMode <= 0 then
        subMode = tonumber(read(rawget(_G, "CGameState"), "GameModeID")) or 0
      end
      if subMode <= 0 then
        subMode = tonumber(rawget(_G, "ModeID")) or 0
      end
      local cdt = rawget(_G, "CDataTable")
      local cfg = invoke(cdt, "GetTableData", "BTMode", subMode)
      local mapID = tonumber(read(cfg, "MapID")) or 0
      if mapID <= 0 then
        mapID = tonumber(rawget(_G, "MapID")) or 0
      end
      local map = 0 < mapID and invoke(cdt, "GetTableData", "Map", mapID) or nil
      local game = rawget(_G, "CGame")
      use(invoke(game, "GetMapName", game), "CGame.GetMapName")
      if mapName == "" then
        for _, field in ipairs({
          "MapPath",
          "MapNameInternal",
          "MapKey",
          "ShowName",
          "MapName"
        }) do
          if use(read(map, field), "Map." .. field) then
            break
          end
        end
      end
      if mapName == "" then
        use(invoke(native, "GetMapNameInternal"), "GameMainConfig.GetMapNameInternal")
      end
      if mapName == "" then
        use(invoke(native, "GetMapType", subMode), "GameMainConfig.GetMapType")
      end
      if mapName == "" then
        local ui = module("client.common.ui_util")
        local instance = invoke(ui, "GetGameInstance")
        local ok, statics = pcall(import, "GameplayStatics")
        if ok and instance then
          use(invoke(statics, "GetCurrentLevelName", instance, true), "GameplayStatics.GetCurrentLevelName")
        end
      end
      if mapName == "" then
        use(invoke(mgr, "GetMapKeyBySubMode", subMode), "match.GetMapKeyBySubMode")
      end
      if mapName == "" then
        use(invoke(mgr, "GetMapNameBySubMode", subMode), "match.GetMapNameBySubMode")
      end
      local mainMode = tonumber(read(mgr, "nSelectMatchID")) or 0
      if mainMode <= 0 and cdt and type(cdt.GetTable) == "function" and 0 < subMode then
        local ok, value = pcall(subModeOwner, cdt, subMode)
        if ok then
          mainMode = tonumber(value) or 0
        end
      end
      local localName = clean(invoke(mgr, "GetClassicModeWord", mainMode, subMode))
      if localName == "" then
        localName = rowName(invoke(cdt, "GetTableData", "MatchModeTable", mainMode))
      end
      if localName == "" then
        localName = rowName(cfg)
      end
      local ok, label = pcall(modeLabel, subMode, mainMode, tonumber(read(mgr, "nSelectMatchID")) or 0, cfg, localName)
      modeName = ok and clean(label) or localName
      if modeName == "" then
        modeName = localName
      end
      if modeName == "" then
        modeName = "?"
      end
      local fpp = read(cfg, "IsFpp")
      if fpp and fpp ~= 0 and fpp ~= false then
        modeName = modeName .. " [FPP]"
      end
      if mapName == "" then
        mapName = "Unknown"
      end
      if current then
        current.MatchInfo = {
          Map = mapName,
          Source = source,
          SubMode = subMode,
          MapID = mapID
        }
      end
      local esc = function(v)
        return (tostring(v):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
      end
      return esc(mapName), esc(modeName)
    end
    local metroKills = type(params) == "table" and params.MetroExtraction and tonumber(params.MetroKills)
    local kills = metroKills and metroKills == metroKills and 0 <= metroKills and metroKills < 100000 and math.floor(metroKills) or killsNow()
    local uid = "***"
    pcall(function()
      local value = tostring(_G.DataMgr.roleData.uid or "")
      if 8 <= #value then
        uid = value:sub(1, 3) .. "****" .. value:sub(8)
      elseif 5 <= #value then
        uid = value:sub(1, 3) .. "****"
      elseif 0 < #value then
        uid = "****"
      end
    end)
    local nickname = ""
    pcall(function()
      nickname = tostring(_G.DataMgr.roleData.nickName or "")
    end)
    if 3 < #nickname then
      nickname = nickname:sub(1, 3) .. "*****"
    end
    local snapMap, snapMode = matchInfo()
    local snapshot = {
      nickname = nickname,
      map = snapMap,
      mode = snapMode,
      rank = rankCaption(),
      uid = uid,
      time = os.date("%d-%m-%Y %H:%M:%S")
    }
    A.Snapshot = snapshot
    if not timer(4, function()
      capture(kills, snapshot)
    end) then
      finish("Timer is unavailable")
      return false
    end
    return true
  end
  
  function A.OnMetroResult(data)
    if type(data) ~= "table" or type(data.metro) ~= "table" or data.Reason ~= "win" or data.is_team_result == true or data.is_team_result == 1 then
      return false
    end
    A.MetroSeen = A.MetroSeen or setmetatable({}, {__mode = "k"})
    if A.MetroSeen[data] then
      return false
    end
    A.ResultMapContext = {
      SubMode = data.sub_mode,
      At = os.time()
    }
    A.LastTrigger = "MetroExtraction"
    local uid = _G.DataMgr and _G.DataMgr.roleData and _G.DataMgr.roleData.uid
    local kills
    if uid ~= nil and type(data.TeammateList) == "table" then
      for _, role in pairs(data.TeammateList) do
        if type(role) == "table" and tostring(role.UID) == tostring(uid) then
          kills = tonumber(role.Kill)
          break
        end
      end
    end
    local accepted = A.OnWin({
      MetroExtraction = true,
      MetroKills = kills,
      Reason = "win"
    })
    if accepted then
      A.MetroSeen[data] = true
    end
    return accepted
  end
  
  function A.InstallResultHook()
    local result = module("GameLua.Mod.BRMod.Client.BattleResult.GameOverTips.BattleResultCountDownLogic")
    if not result or type(result.OnResultProcessStart) ~= "function" then
      return false
    end
    _G.ultimateAutoFeedbackResultHooks = _G.ultimateAutoFeedbackResultHooks or setmetatable({}, {__mode = "k"})
    if _G.ultimateAutoFeedbackResultHooks[result] == result.OnResultProcessStart then
      A.ResultHooked = true
      return true
    end
    local original = result.OnResultProcessStart
    
    function result:OnResultProcessStart(...)
      local active = _G.ultimateAutoFeedback
      if active and self then
        active.ResultMapContext = {
          SubMode = self.sub_mode,
          At = os.time()
        }
      end
      local values = table.pack(original(self, ...))
      pcall(function()
        local current = _G.ultimateAutoFeedback
        if current and self and self.BattleReason == "win" and tonumber(self.Rank) == 1 then
          current.LastTrigger = "BattleResultCountDownLogic"
          current.OnWin({Reason = "win", ShowedWinLogo = true})
        end
      end)
      return unpackValues(values, 1, values.n)
    end
    
    _G.ultimateAutoFeedbackResultHooks[result] = result.OnResultProcessStart
    A.ResultHooked = true
    return true
  end
  
  function A.PollX1Result()
    if not enabled() or A.Busy then
      return false
    end
    local mgr = rawget(_G, "SubsystemMgr")
    if not mgr or type(mgr.Get) ~= "function" then
      return false
    end
    local ok, accepted = pcall(function()
      local sub = mgr:Get("BattleResultSubSystem")
      if not sub or type(sub.GetResultProcessLogic) ~= "function" then
        return false
      end
      local logic = sub:GetResultProcessLogic("BattleResultChickenDrawLogic")
      if not logic or logic.Reason ~= "win" then
        return false
      end
      if A.LastWinAt and os.time() - A.LastWinAt < 90 then
        return false
      end
      A.LastTrigger = "X1_BattleResultChickenDrawLogic"
      return A.OnWin({
        Reason = "win",
        ShowedWinLogo = true,
        X1Poll = true
      })
    end)
    return ok and accepted == true
  end
  
  function A.ProbeImageIO()
  end
  
  function A.StatusText()
    local text = "Auto Feedback: " .. (enabled() and "ON" or "OFF") .. [[

UI Hook: ]] .. (A.Hooked and "Attached" or "Not attached") .. [[

Match Result Hook: ]] .. (A.ResultHooked and "Attached" or "Not attached") .. [[

Victory Event: ]] .. (A.LastWinAt and "Received" or "Not received") .. [[

Processing: ]] .. (A.Busy and "Yes" or "No") .. [[

Status: ]] .. tostring(A.Status)
    return text
  end
  
  function A.ShowStatus()
    A.ProbeImageIO()
    local text = A.StatusText()
    local box = module("client.slua.logic.common.logic_common_msg_box")
    if box and type(box.Show) == "function" then
      pcall(box.Show, 1, "Feedback Status", text, function()
      end, nil, "Close")
    else
      status(text, true)
    end
    return text
  end
  
  _G.ultimateAutoFeedbackHooks = _G.ultimateAutoFeedbackHooks or setmetatable({}, {__mode = "k"})
  
  function A.Install()
    if not enabled() then
      return false
    end
    local resultHook = A.InstallResultHook()
    local ui = _G.UIManager or module("client.slua_ui_framework.manager")
    if not ui or type(ui.ShowUI) ~= "function" then
      return resultHook
    end
    if _G.ultimateAutoFeedbackHooks[ui] == ui.ShowUI then
      A.Hooked = true
      return true
    end
    local original = ui.ShowUI
    local pack = function(...)
      return {
        n = select("#", ...),
        ...
      }
    end
    
    function ui.ShowUI(config, params, ...)
      local result = pack(original(config, params, ...))
      pcall(function()
        local current = _G.ultimateAutoFeedback
        local configs = ui.UI_Config_InGame
        local winner = configs and configs.GameOverCountDown_UIBP
        if current and winner and config == winner and type(params) == "table" and (params.Reason == "win" or params.ShowedWinLogo == true) then
          current.LastTrigger = "UIManager.ShowUI"
          current.OnWin(params)
        elseif current and configs and configs.XTBattleResultAll and config == configs.XTBattleResultAll then
          local data = type(params) == "table" and params.Data or nil
          if not data then
            local legacy = package.loaded["GameLua.Mod.TPlan.Client.logicXtBattleResult"]
            data = legacy and legacy.Data
          end
          if current.OnMetroResult then
            current.OnMetroResult(data)
          end
        end
      end)
      return unpackValues(result, 1, result.n)
    end
    
    _G.ultimateAutoFeedbackHooks[ui] = ui.ShowUI
    A.Hooked = true
    return true
  end
  
  function A.SetEnabled(value)
    local on = true
    _G.MWConfig.AutoFeedbackEnabled = true
    if on and not ready() then
      return false
    end
    if on then
      local installed = A.Install()
      status(installed and "Enabled; waiting for a victory (does not send on Telegram /start)" or "Enabled; waiting for UIManager to attach the victory event", true)
    else
      A.Cancel()
      status("Disabled; a previously submitted request may still complete", true)
    end
    return true
  end
  
  if _G.ultimateRuntimeGuard and _G.ultimateRuntimeGuard.Start then
    _G.ultimateRuntimeGuard.Start("xvaluexAutoFeedbackInstall", 3, function()
      _G.MWConfig.AutoFeedbackEnabled = true
      if enabled() then
        A.Install()
        A.PollX1Result()
      elseif A.Busy then
        A.Cancel()
      end
    end, 2)
  end
end
_G.MWConfig = _G.MWConfig or {}
_G.MWConfig.AutoFeedbackEnabled = true

local function X1AutoFeedbackRetry()
  local feedback = _G.ultimateAutoFeedback
  if feedback then
    pcall(feedback.Install)
    pcall(feedback.PollX1Result)
  end
  local okTicker, ticker = pcall(require, "common.time_ticker")
  if okTicker and ticker and type(ticker.AddTimerOnce) == "function" then
    pcall(ticker.AddTimerOnce, 2, X1AutoFeedbackRetry)
  end
end

local okTicker, ticker = pcall(require, "common.time_ticker")
if okTicker and ticker and type(ticker.AddTimerOnce) == "function" then
  pcall(ticker.AddTimerOnce, 2, X1AutoFeedbackRetry)
else
  pcall(function()
    local feedback = _G.ultimateAutoFeedback
    if feedback then
      feedback.Install()
    end
  end)
end
local V_X1_WatermarkWidget
local CreateV_X1_Watermark = function()
  if V_X1_WatermarkWidget and slua and slua.isValid and slua.isValid(V_X1_WatermarkWidget) then
    return
  end
  pcall(function()
    local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock")
    if not txt or not slua.isValid(txt) then
      return
    end
    local hud = require("game_frontend_hud")
    if not (hud and hud.AddToContainer and UIContainers) or not UIContainers.Top then
      return
    end
    hud.AddToContainer(UIContainers.Top, txt, 9999)
    txt:SetText("")
    local applyWatermarkRGB = function(hue)
      local h = hue % 1 * 6
      local x = 1 - math.abs(h % 2 - 1)
      local r, g, b = 0, 0, 0
      if h < 1 then
        r, g, b = 1, x, 0
      elseif h < 2 then
        r, g, b = x, 1, 0
      elseif h < 3 then
        r, g, b = 0, 1, x
      elseif h < 4 then
        r, g, b = 0, x, 1
      elseif h < 5 then
        r, g, b = x, 0, 1
      else
        r, g, b = 1, 0, x
      end
      local color = FLinearColor(r, g, b, 1)
      if FSlateColor then
        txt:SetColorAndOpacity(FSlateColor(color))
      else
        txt:SetColorAndOpacity(color)
      end
    end
    local okTicker, ticker = pcall(require, "common.time_ticker")
    if okTicker and ticker and type(ticker.AddTimerOnce) == "function" then
      local startedAt = os.clock()
      
      local function tickRGB()
        if not (V_X1_WatermarkWidget and slua and slua.isValid) or not slua.isValid(V_X1_WatermarkWidget) then
          return
        end
        pcall(applyWatermarkRGB, (os.clock() - startedAt) * 0.12)
        pcall(ticker.AddTimerOnce, 0.05, tickRGB)
      end
      
      pcall(ticker.AddTimerOnce, 0.05, tickRGB)
    end
    if txt.Font then
      local font = txt.Font
      font.Size = 14
      font.TypefaceFontName = "Bold"
      txt.Font = font
    end
    local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
    if WidgetLayoutLibrary then
      local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(txt)
      if slot then
        slot:SetAnchors(FAnchors(0, 1, 0, 1))
        slot:SetAlignment(FVector2D(0, 1))
        slot:SetPosition(FVector2D(25, -45))
        slot:SetSize(FVector2D(220, 30))
      end
    end
    if UEnums and UEnums.ESlateVisibility then
      txt:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
    end
    V_X1_WatermarkWidget = txt
  end)
end
pcall(CreateV_X1_Watermark)

local function RetryV_X1_Watermark()
  pcall(CreateV_X1_Watermark)
  local okTicker, ticker = pcall(require, "common.time_ticker")
  if okTicker and ticker and type(ticker.AddTimerOnce) == "function" then
    pcall(ticker.AddTimerOnce, 3, RetryV_X1_Watermark)
  end
end

local okX1Ticker, x1Ticker = pcall(require, "common.time_ticker")
if okX1Ticker and x1Ticker and type(x1Ticker.AddTimerOnce) == "function" then
  pcall(x1Ticker.AddTimerOnce, 3, RetryV_X1_Watermark)
end
-- ============================================================
-- LOGIN UI + LICENSE AUTH MODULE (diambil dari Reverensi.lua)
-- Bagian bypass/anti-cheat dari file referensi tidak disertakan.
-- ============================================================
local priorBinding=_G.__LunarEmbeddedLoginBinding
if priorBinding and type(priorBinding.Unbind)=="function" then pcall(priorBinding.Unbind) end
local embeddedLogin=(function()
-- Standalone license module for the same PUBG/SLua runtime.
-- require("UXOfficialLogin") returns the public API; Start() opens key UI.
-- No BRPlayerCharacterBase, ESP, wallhack or aimbot is declared here.
local existing=_G.UXOfficialLogin
if existing and existing.Version=="UXOfficialLogin.1" and not existing.Stopped then return existing end
if existing and existing.Stop then pcall(existing.Stop) end
if _G.LunarLoginRuntime and _G.LunarLoginRuntime.DestroyUI then pcall(_G.LunarLoginRuntime.DestroyUI) end
_G.LunarLoginRuntime=nil
local API={Version="UXOfficialLogin.1",Started=false,Stopped=false,PendingTimer=false,Subscribers={},Errors=0}
_G.UXOfficialLogin=API
local g_UXOfficial_ESPSettingsFile = "UXOfficial_UMG_ESP_settings.lua"
local function g_UXOfficial_ESPSettingsPaths()
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.tencent.igfit/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "Documents/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        "ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile,
        g_UXOfficial_ESPSettingsFile
    }
    local home=nil
    pcall(function() if os and os.getenv then home=os.getenv("HOME") end end)
    if type(home)=="string" and home~="" then
        table.insert(paths,1,home.."/Documents/ShadowTrackerExtra/Saved/SaveGames/"..g_UXOfficial_ESPSettingsFile)
    end
    return paths
end
-- Replace the SaveGames file only after write/flush/close succeed where Lua
-- exposes rename. A failed temporary write keeps the last saved file intact.
local function g_UXOfficial_ESPWriteSettings(path,payload)
    local atomic=os and type(os.rename)=="function"
    local target=atomic and path..".tmp" or path
    local opened,file=pcall(io.open,target,"w")
    if not opened or not file then return false,"Open failed: "..target end
    local closed=false
    local ok,err=pcall(function()
        local result,reason=file:write(payload)
        assert(result,reason or "Settings write failed")
        if file.flush then local flushed,why=file:flush();assert(flushed,why or "Settings flush failed") end
        local result,reason=file:close();closed=true
        assert(result,reason or "Settings close failed")
    end)
    if not closed then pcall(function() file:close() end) end
    if ok and atomic then
        local called,result,reason=pcall(os.rename,target,path)
        ok=called and result~=nil and result~=false
        err=ok and nil or (reason or result or "Settings rename failed")
    end
    if not ok and atomic and os.remove then pcall(os.remove,target) end
    return ok,err,atomic
end

local g_UXOfficial_ESPLoadedSettingsPath=nil


-- One authorization session per Lua process; gameplay identity never owns it.
do
    local licenseScope
local SCRIPT_BUILD = "7372" -- Samakan dengan /setbuild BRK75 pada Worker.
local UXOfficialLicenseConfig = {
    url = 'https://key-ui-login.riskibambela01.workers.dev/auth', game = 'PUBG',
    timeout = 10, clockSkew = 120, expiryPath = nil,
    manualExpiry = "2030-12-28 23:59:59", tamperTolerance = 5,
    secret = 'DIAMONDYT',
}

local UXOfficialLicenseCore = (function()
    local Primitives = (function()
        local floor, abs, max = math.floor, math.abs, math.max
        local byte, char, format = string.byte, string.char, string.format
        local U32 = 4294967296
        local AND, XOR = {}, {}
        for a = 0, 15 do for b = 0, 15 do
            local av, bv, both, different, place = a, b, 0, 0, 1
            for _ = 1, 4 do
                local x, y = av % 2, bv % 2
                if x == 1 and y == 1 then both = both + place end
                if x ~= y then different = different + place end
                av, bv, place = floor(av / 2), floor(bv / 2), place * 2
            end
            AND[a * 16 + b], XOR[a * 16 + b] = both, different
        end end
        local function bitop(a, b, lookup)
            local value, place = 0, 1
            for _ = 1, 8 do
                value = value + lookup[(a % 16) * 16 + b % 16] * place
                a, b, place = floor(a / 16), floor(b / 16), place * 16
            end
            return value
        end
        local function band(a, b) return bitop(a, b, AND) end
        local function bxor(a, b) return bitop(a, b, XOR) end
        local function rol(value, amount)
            local divisor = 2 ^ (32 - amount)
            return (value % divisor) * 2 ^ amount + floor(value / divisor)
        end
        local function little32(value)
            return char(value % 256, floor(value / 256) % 256,
                floor(value / 65536) % 256, floor(value / 16777216) % 256)
        end
        local K = {
            0xd76aa478,0xe8c7b756,0x242070db,0xc1bdceee,0xf57c0faf,0x4787c62a,0xa8304613,0xfd469501,
            0x698098d8,0x8b44f7af,0xffff5bb1,0x895cd7be,0x6b901122,0xfd987193,0xa679438e,0x49b40821,
            0xf61e2562,0xc040b340,0x265e5a51,0xe9b6c7aa,0xd62f105d,0x02441453,0xd8a1e681,0xe7d3fbc8,
            0x21e1cde6,0xc33707d6,0xf4d50d87,0x455a14ed,0xa9e3e905,0xfcefa3f8,0x676f02d9,0x8d2a4c8a,
            0xfffa3942,0x8771f681,0x6d9d6122,0xfde5380c,0xa4beea44,0x4bdecfa9,0xf6bb4b60,0xbebfbc70,
            0x289b7ec6,0xeaa127fa,0xd4ef3085,0x04881d05,0xd9d4d039,0xe6db99e5,0x1fa27cf8,0xc4ac5665,
            0xf4292244,0x432aff97,0xab9423a7,0xfc93a039,0x655b59c3,0x8f0ccc92,0xffeff47d,0x85845dd1,
            0x6fa87e4f,0xfe2ce6e0,0xa3014314,0x4e0811a1,0xf7537e82,0xbd3af235,0x2ad7d2bb,0xeb86d391
        }
        local SHIFT = {7,12,17,22,5,9,14,20,4,11,16,23,6,10,15,21}
        local function md5_raw(input)
            assert(type(input) == "string", "MD5 input must be a string")
            local size = #input
            local message = input .. char(128) .. string.rep(char(0), (55 - size) % 64)
                .. little32((size * 8) % U32) .. little32(floor(size / 536870912))
            local h0, h1, h2, h3 = 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476
            local words = {}
            for offset = 1, #message, 64 do
                for j = 0, 15 do
                    local a, b, c, d = byte(message, offset + j * 4, offset + j * 4 + 3)
                    words[j] = a + b * 256 + c * 65536 + d * 16777216
                end
                local a, b, c, d = h0, h1, h2, h3
                for i = 0, 63 do
                    local f, g, shiftBase
                    if i < 16 then
                        f, g, shiftBase = band(b, c) + band(U32 - 1 - b, d), i, 0
                    elseif i < 32 then
                        f, g, shiftBase = band(d, b) + band(U32 - 1 - d, c), (5 * i + 1) % 16, 4
                    elseif i < 48 then
                        f, g, shiftBase = bxor(bxor(b, c), d), (3 * i + 5) % 16, 8
                    else
                        local bOrNotD = U32 - 1 - band(U32 - 1 - b, d)
                        f, g, shiftBase = bxor(c, bOrNotD), (7 * i) % 16, 12
                    end
                    local nextB = (b + rol((a + f + K[i + 1] + words[g]) % U32,
                        SHIFT[shiftBase + i % 4 + 1])) % U32
                    a, b, c, d = d, nextB, b, c
                end
                h0, h1, h2, h3 = (h0 + a) % U32, (h1 + b) % U32, (h2 + c) % U32, (h3 + d) % U32
            end
            return little32(h0) .. little32(h1) .. little32(h2) .. little32(h3)
        end
        local function hex(input)
            return (input:gsub(".", function(c) return format("%02x", byte(c)) end))
        end
        local function md5(input) return hex(md5_raw(input)) end
        local function form_encode(input)
            assert(type(input) == "string", "Form value must be a string")
            return (input:gsub("[^A-Za-z0-9%-%._~ ]", function(c)
                return format("%%%02X", byte(c)) end):gsub(" ", "+"))
        end
        local function constant_time_equal(a, b)
            if type(a) ~= "string" or type(b) ~= "string" then return false end
            local difference = abs(#a - #b)
            for i = 1, max(#a, #b) do
                difference = difference + abs((byte(a, i) or 0) - (byte(b, i) or 0))
            end
            return difference == 0
        end
        local function name_uuid(input)
            local digest = md5_raw(input)
            local h = hex(digest:sub(1,6) .. char(byte(digest,7) % 16 + 48)
                .. digest:sub(8,8) .. char(byte(digest,9) % 64 + 128) .. digest:sub(10))
            return h:sub(1,8) .. "-" .. h:sub(9,12) .. "-" .. h:sub(13,16)
                .. "-" .. h:sub(17,20) .. "-" .. h:sub(21,32)
        end
        return {md5 = md5, md5_raw = md5_raw, form_encode = form_encode,
                constant_time_equal = constant_time_equal, name_uuid = name_uuid}
    end)()

    local SESSION_KEY='__LunarLicenseSessionV7'
    local function loadSession()
        local t=rawget(_G,SESSION_KEY)
        if type(t)=='table' and t.authorized==true and t.scope==licenseScope then return t end
    end
    local function saveSession(expiresAt)
        _G[SESSION_KEY]={authorized=true,expiresAt=expiresAt,scope=licenseScope}
    end
    local function clearSession() _G[SESSION_KEY]=nil end

    local CreateLocalExpiry = function(cfg)
        local E = {}
        local expiredText = 'Mod expired. DM @UX_Official for renewal.'
        local tamperText  = "Don't be over smart"
        local blockedMessage, blockedPhase
        local function finite(n) return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge end
        local function parse(text)
            if type(text) ~= 'string' then return nil end
            local y,m,d,h,n,s = text:match('^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$')
            y,m,d,h,n,s = tonumber(y),tonumber(m),tonumber(d),tonumber(h),tonumber(n),tonumber(s)
            if not y or not m or not d or not h or not n or not s or y < 1970 or y > 9999 or m < 1 or m > 12 or h > 23 or n > 59 or s > 59 then return nil end
            local leap = y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)
            local months = {31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
            if d < 1 or d > months[m] then return nil end
            local prior = y - 1
            local days = 365 * (y - 1970) + math.floor(prior / 4) - math.floor(1969 / 4)
                - math.floor(prior / 100) + math.floor(1969 / 100)
                + math.floor(prior / 400) - math.floor(1969 / 400)
            for i = 1, m - 1 do days = days + months[i] end
            return (days + d - 1) * 86400 + h * 3600 + n * 60 + s - 6 * 3600
        end
        local configured = type(cfg.manualExpiry) == 'string' and cfg.manualExpiry:match('^%s*(.-)%s*$') or cfg.manualExpiry
        local expiry = parse(configured)
        local skew = cfg.clockSkew or 120
        if configured ~= nil and configured ~= '' and not expiry then
            blockedMessage, blockedPhase = 'Invalid local expiry date. Use YYYY-MM-DD HH:MM:SS.', 'error'
        end
        local function block(message, phase)
            if not blockedMessage then blockedMessage, blockedPhase = message, phase end
            return false, blockedMessage, blockedPhase
        end
        function E.Status() return not blockedMessage, blockedMessage, blockedPhase end
        function E.MarkTampered() return block(tamperText, 'tampered') end
        function E.GetExpiry() return expiry end
        function E.Accept(server, now, world, phone, rtt)
            if blockedMessage then return E.Status() end
            if not finite(server) or not finite(now) or now < 0 or world == nil
                or not finite(rtt) or rtt < 0 or not finite(phone) then
                return block('Clock verification unavailable.', 'error')
            end
            if math.abs(phone - server) > skew + rtt then return E.MarkTampered() end
            if expiry and server + rtt >= expiry then return block(expiredText, 'expired') end
            return true
        end
        return E
    end

    local CreateAuth = function(P, cfg, deps)
        local A = {}
        licenseScope=P.md5(cfg.url.."\0"..cfg.game.."\0"..cfg.secret)
        local phase, message = 'locked', 'Enter your key to sign in.'
        local allowed, pending, generation = false, nil, 0
        local expiresAt
        local lastRequestLatencyMs, lastResponseTime, lastResponseWorld
        local startFn, stopFn, payloadStarted, restartRequired
        local localExpiry = deps.localExpiry
        do
            local stored = loadSession()
            if stored then
                allowed = true; expiresAt = stored.expiresAt
                phase, message = 'active', 'Session restored'
            end
        end
        if localExpiry then
            local ok, text, state = localExpiry.Status()
            if not ok then message, phase = text, state end
        end
        local function finite(n) return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge end
        local function readClock()
            local ok, n, w = pcall(deps.clock)
            if ok and finite(n) and n >= 0 and w ~= nil then return n, w end
        end
        local function notify(text, state)
            message, phase = text, state
            if type(deps.status) == 'function' then pcall(deps.status, text, state) end
        end
        local function stopPayload()
            if payloadStarted then
                payloadStarted = false
                local ok, accepted = pcall(stopFn)
                if not ok or accepted == false then restartRequired = true end
            end
        end
        local function revoke(text, state)
            generation = generation + 1
            allowed, pending, expiresAt = false, nil, nil
            lastRequestLatencyMs, lastResponseTime, lastResponseWorld = nil, nil, nil
            stopPayload()
            local localDenied = false
            if localExpiry then
                local ok, localText, localPhase = localExpiry.Status()
                if not ok then text, state, localDenied = localText, localPhase, true end
            end
            notify(restartRequired and not localDenied
                and 'Restart required: payload cleanup failed.' or text, state or 'error')
        end
        local function startPayload()
            if payloadStarted or not startFn then return true end
            payloadStarted = true
            local before = generation
            local ok, accepted = pcall(startFn)
            if not ok or accepted == false then
                restartRequired = true
                revoke('Restart required: offline script startup failed.', 'error')
                return false
            end
            return generation == before and allowed
        end
        local function denyReason(reason)
            if type(reason) ~= 'string' then return 'Expired' end
            local lower = reason:sub(1, 120):lower():gsub('[_%s%-]+', ' ')
            if lower == 'max devices' or lower == 'maximum devices'
                or lower == 'max devices reached' then return 'Max Devices' end
            local clean = reason
            for _, field in ipairs({'key', 'serial'}) do
                if pending and type(pending[field]) == 'string' and #pending[field] > 0 then
                    local needle = pending[field]:gsub('([^%w])', '%%%1')
                    clean = clean:gsub(needle, '[' .. field .. ']')
                end
            end
            if type(cfg.secret) == 'string' and #cfg.secret > 0 then
                clean = clean:gsub(cfg.secret:gsub('([^%w])', '%%%1'), '[credential]')
            end
            clean = clean:gsub('[%c]', ' '):sub(1, 120)
            return clean == '' and 'Expired' or ('Expired: ' .. clean)
        end
        local function configuredExpiry(result)
            if cfg.expiryPath == nil then return nil, true end
            if type(cfg.expiryPath) ~= 'table' or #cfg.expiryPath == 0 then return nil, false end
            local v = result
            for _, name in ipairs(cfg.expiryPath) do
                if type(v) ~= 'table' then return nil, false end
                v = rawget(v, name)
            end
            return v, finite(v) and v > 0 and v % 1 == 0
        end
        local function begin(key)
            if restartRequired or pending then return false end
            if localExpiry then
                local ok, text, state = localExpiry.Status()
                if not ok then revoke(text, state); return false end
            end
            if type(key) ~= 'string' then key = '' end
            key = key:match('^%s*(.-)%s*$')
            if #key == 0 or #key > 512 then
                revoke('Expired: enter a valid key.', 'denied'); return false
            end
            if not key:match('^RISKI%-BAN%-%d%d%d%d$') then
                revoke('Invalid Key format. Use RISKI-BAN-1234.', 'denied'); return false
            end
            local now, world = readClock()
            if not now then
                revoke('Phone clock unavailable. Please try again.', 'error'); return false
            end
            local okSerial, serial = pcall(deps.serial, key)
            if not okSerial or type(serial) ~= 'string' or #serial == 0 or #serial > 512 then
                local failure=tostring(serial)
                local text='Device identifier unavailable.'
                if not okSerial and failure:find('DEVICE_CACHE_CONFLICT',1,true) then
                    text='Saved device records conflict. Restore the registered device backup.'
                elseif not okSerial and failure:find('DEVICE_CACHE_RECOVERY_REQUIRED',1,true) then
                    text='Saved device data could not be recovered. Check storage or restore its backup.'
                elseif not okSerial and failure:find('DEVICE_CACHE_SAVE_FAILED',1,true) then
                    text='Device cache could not be saved. Check game storage access.'
                end
                revoke(text,'error');return false
            end
            generation = generation + 1
            local requestId = generation
            pending = {id = requestId, key = key, serial = serial,
                       started = now, world = world, deadline = now + cfg.timeout}
            notify('Signing in...', 'pending')
            if not pending or pending.id ~= requestId or generation ~= requestId then return false end
            -- RISKI BAN Worker API: POST /auth expects JSON {key, device, build}.
            -- Build must match the current global Build configured by the administrator.
            local body = '{"key":"' .. key .. '","device":"' .. serial .. '","build":"' .. SCRIPT_BUILD .. '"}'
            local function received(success, raw)
                if not pending or pending.id ~= requestId or generation ~= requestId then return end
                local current, worldNow = readClock()
                if not current or worldNow ~= pending.world or current < pending.started
                    or current >= pending.deadline then
                    revoke('Request expired. Please sign in again.', 'error'); return
                end
                if success ~= true or type(raw) ~= 'string' or #raw == 0 or #raw > 32768 then
                    revoke('Connection failed. Please try again.', 'error'); return
                end
                local ok, result = pcall(deps.decode, raw)
                if not ok or type(result) ~= 'table' then
                    revoke('Invalid server response.', 'error'); return
                end
                if result.success ~= true then
                    local reasons = {
                        missing = 'Key or device identifier is missing.',
                        invalid = 'Invalid Key. Please get a valid Key from the bot.',
                        blocked = 'This Key has been blocked. Contact the administrator.',
                        expired = 'This Key has expired.',
                        device_limit = 'This Key has reached its device limit.',
                        build_disabled = 'Login is temporarily disabled by the administrator.',
                        build_mismatch = 'This script Build is outdated. Please update the script.',
                    }
                    local reason = reasons[tostring(result.reason or '')] or 'Login rejected by the server.'
                    revoke(reason, 'denied'); return
                end
                if result.active ~= true or result.device_bound ~= true then
                    revoke('Incomplete server authorization response.', 'denied'); return
                end
                -- Server validates status, expiry and device binding. Keep the existing
                -- local clock/tamper guard and session flow without the legacy MD5 token.
                local okWall, wall = pcall(deps.wall)
                if not okWall or not finite(wall) then
                    revoke('Phone clock unavailable. Please try again.', 'error'); return
                end
                expiresAt = nil -- Expiry is enforced authoritatively by Worker on each login.
                lastRequestLatencyMs = (current - pending.started) * 1000
                lastResponseTime, lastResponseWorld = current, worldNow
                pending = nil
                allowed = true
                -- Do not cache authorization: each fresh script session must revalidate with Worker.
                if not startPayload() then return end
                notify('Login successful.', 'active')
            end
            local ok, accepted = pcall(deps.post, cfg.url,
                {['Content-Type'] = 'application/json'},
                body, received, cfg.timeout)
            if not ok or accepted == false then
                revoke('HTTP request could not start.', 'error'); return false
            end
            return true
        end
        function A.Login(key) if allowed then return false end; return begin(key) end
        function A.Tick()
            if not pending then return end
            local now, world = readClock()
            if not now or world ~= pending.world or now < pending.started then
                revoke('Login clock unavailable. Please try again.', 'locked'); return
            end
            if now >= pending.deadline then
                revoke('Request timed out. Please try again.', 'error')
            end
        end
        function A.IsAuthorized()
            if allowed and not restartRequired then return true end
            local stored = loadSession()
            if stored and not restartRequired then
                allowed = true; expiresAt = stored.expiresAt; return true
            end
            return false
        end
        function A.Logout() clearSession(); revoke('Expired: signed out.', 'locked') end
        function A.FailClosed(text, requiresRestart)
            if requiresRestart == true then restartRequired = true end
            revoke(text or 'Online access unavailable.', 'error')
        end
        function A.ReportClockTampering()
            if localExpiry then localExpiry.MarkTampered() end
            revoke("Don't be over smart", 'tampered')
        end
        function A.Bind(onStart, onStop)
            if type(onStart) ~= 'function' or type(onStop) ~= 'function' then
                return false, 'START_AND_STOP_REQUIRED'
            end
            if startFn and (startFn ~= onStart or stopFn ~= onStop) then return false, 'ALREADY_BOUND' end
            startFn, stopFn = onStart, onStop
            if A.IsAuthorized() then return startPayload() end
            return true
        end
        function A.Unbind()
            revoke('Offline script disconnected.', 'locked')
            startFn, stopFn = nil, nil
        end
        function A.GetRemainingSeconds() return nil end
        function A.GetState()
            local authorized = A.IsAuthorized()
            local sample, age
            if authorized and lastRequestLatencyMs ~= nil then
                local now, world = readClock()
                if now and world == lastResponseWorld and now >= lastResponseTime then
                    sample, age = lastRequestLatencyMs, now - lastResponseTime
                end
            end
            return {
                phase = phase, message = message, authorized = authorized,
                sessionAuthorized = authorized, expiresAt = expiresAt,
                accessPolicy = "game_session", expiryCheckPolicy = "login_only",
                periodicRecheck = false, pending = pending ~= nil,
                linked = startFn ~= nil, restartRequired = restartRequired == true,
                lastRequestLatencyMs = sample, lastRequestLatencyAgeSeconds = age,
                latencyScope = "license_http_round_trip"
            }
        end
        return A
    end

    local Core = {Primitives = Primitives, createExpiry = CreateLocalExpiry}
    function Core.new(config, dependencies)
        assert(type(config) == 'table' and type(dependencies) == 'table',
            'License configuration and dependencies required')
        local deps = {}
        for key, value in pairs(dependencies) do deps[key] = value end
        if deps.localExpiry == nil then deps.localExpiry = CreateLocalExpiry(config) end
        return CreateAuth(Primitives, config, deps)
    end
    return Core
end)()

    local UI={Version="LunarLoginModule.UI.2"}
    local function member(o,k)
        if o==nil then return nil end
        local ok,v=pcall(function() return o[k] end);if ok then return v end
    end
    local function valid(o)
        if o==nil then return false end
        local ok,v=pcall(slua.isValid,o);return ok and v==true
    end
    local vectorClass=rawget(_G,"FVector2D") or import("Vector2D")
    local colorClass=rawget(_G,"FLinearColor") or import("LinearColor")
    local anchorClass=rawget(_G,"Anchors")
    local importedAnchorClass
    pcall(function() importedAnchorClass=import("Anchors") end)
    local function vector(x,y) return vectorClass(x,y) end
    local function color(r,g,b,a)
        local function linear(v) v=v/255;if v<=0.04045 then return v/12.92 end;return ((v+0.055)/1.055)^2.4 end
        return colorClass(linear(r),linear(g),linear(b),a or 1)
    end
    local function visibility(w,v)
        local fn=member(w,"SetWidgetVisibility") or member(w,"SetVisibility")
        assert(type(fn)=="function","UI_VISIBILITY_UNAVAILABLE");fn(w,v)
    end
    local function parent()
        local ok,t=pcall(require,"GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        if not ok or type(member(t,"GetMainControlBaseUI"))~="function" then return end
        local found,root=pcall(t.GetMainControlBaseUI);if not found or not valid(root) then return end
        local p=member(root,"CanvasPanel_0");if not valid(p) then p=member(root,"CanvasPanel_42") end
        if valid(p) then return p end
    end
    local function destroy(d)
        if not d then return end
        d.Visible=false
        if d.Event and d.Handle~=nil then pcall(function() d.Event:Remove(d.Handle) end) end
        if valid(d.Container) then pcall(function() d.Container:RemoveFromParent() end) end
        d.Submit=nil;d.Event=nil;d.Handle=nil;d.Container=nil;d.Parent=nil
        d.Input=nil;d.Button=nil;d.GetKeyButton=nil;d.Status=nil;d.Title=nil;d.Detail=nil;d.Hint=nil;d.Design=nil;d.Cache=nil
    end
    -- Approved red/green frame, dark red/green heading, light full-color body.
    -- All gradient/angle/brush work happens at construction. No animation,
    -- background asset, network dependency, text outline or external backdrop.
    function UI.Build(kind,key,status,submit)
        -- Welcome popup removed: do not construct its panel, border, text, or OK button.
        if kind=="welcome" then return nil,"WELCOME_DISABLED" end
        local p=parent();if not p then return nil,"UI_NOT_READY" end
        local enums=UEnums.ESlateVisibility
        local passive=enums.SelfHitTestInvisible
        if enums.Visible==nil or passive==nil then return nil,"UI_ENUM_UNAVAILABLE" end
        local welcome=kind=="welcome"
        local W,H=welcome and 600 or 500,welcome and 276 or 248
        local scale=welcome and 0.8 or 1
        pcall(function()
            local v=p:GetCachedGeometry():GetLocalSize()
            if v.X>24 and v.Y>24 then scale=math.min(scale,(v.X-24)/W,(v.Y-24)/H) end
        end)
        local d={Parent=p,Visible=false,Submit=submit,Scale=scale}
        local ok,buildError=pcall(function()
            local function make(class,outer)
                local w=CGame:NewObjectFromPath("/Script/UMG."..class,outer)
                assert(valid(w),"UI_WIDGET_UNAVAILABLE");return w
            end
            d.Container=make("CanvasPanel",p)
            -- Validate and attach the empty root before allocating static artwork.
            -- Some SLua CanvasSlot bindings expose SetAnchors but not GetAnchors.
            local slot=p:AddChildToCanvas(d.Container)
            assert(slot~=nil,"UI_CANVAS_SLOT_UNAVAILABLE")
            local got,anchors=pcall(function() return anchorClass() end)
            if not got or not anchors then got,anchors=pcall(function() return importedAnchorClass() end) end
            if not got or not anchors then
                local getter=member(slot,"GetAnchors")
                if type(getter)=="function" then got,anchors=pcall(getter,slot) end
            end
            assert(got and anchors,"UI_ANCHORS_UNAVAILABLE")
            anchors.Minimum=vector(.5,.5);anchors.Maximum=vector(.5,.5)
            slot:SetAutoSize(false);slot:SetSize(vector(W,H));slot:SetZOrder(9200)
            slot:SetAnchors(anchors);slot:SetAlignment(vector(.5,.5));slot:SetPosition(vector(0,0))
            local pivot=member(d.Container,"SetRenderTransformPivot")
            if type(pivot)=="function" then pcall(pivot,d.Container,vector(.5,.5)) end
            local resize=member(d.Container,"SetRenderScale")
            if type(resize)=="function" then pcall(resize,d.Container,vector(scale,scale)) end
            visibility(d.Container,passive)
            local design=make("CanvasPanel",d.Container);d.Design=design
            local artRoot=design
            local canCache,cache=pcall(make,"InvalidationBox",d.Container)
            if canCache and valid(cache) and type(member(cache,"SetCanCache"))=="function" then
                local attached=pcall(function()cache:AddChild(design);cache:SetCanCache(true);visibility(cache,passive)end)
                if attached then artRoot=cache;d.Cache=cache end
            end
            local artSlot=d.Container:AddChildToCanvas(artRoot)
            artSlot:SetAutoSize(false);artSlot:SetPosition(vector(0,0));artSlot:SetSize(vector(W,H));artSlot:SetZOrder(1)
            visibility(design,passive)
            local function add(w,x,y,ww,hh,z,dynamic)
                local slot=(dynamic and d.Container or design):AddChildToCanvas(w)
                slot:SetAutoSize(false);slot:SetPosition(vector(x,y));slot:SetSize(vector(ww,hh));slot:SetZOrder(z)
                return slot
            end
            -- Flatten static gradient rectangles before applying 50% alpha.
            -- Overlapping body/badge/button fills must not accumulate opacity.
            local artwork={}
            local function drawRect(x,y,ww,hh,c,z,opacity)
                local w=make("Border",d.Container)
                w:SetBrushColor(colorClass(c.R,c.G,c.B,opacity or .5));visibility(w,passive)
                add(w,x,y,ww,hh,z);return w
            end
            local function rect(x,y,ww,hh,c,z,opacity)
                artwork[#artwork+1]={X=x,Y=y,W=ww,H=hh,C=c,Z=z,A=opacity or .5,Order=#artwork+1}
            end
            local function renderArt()
                table.sort(artwork,function(a,b)
                    if a.Z==b.Z then return a.Order>b.Order end
                    return a.Z>b.Z
                end)
                local covered={}
                local function put(out,x,y,w,h)
                    if w>.00001 and h>.00001 then out[#out+1]={X=x,Y=y,W=w,H=h} end
                end
                for _,shape in ipairs(artwork) do
                    local pieces={{X=shape.X,Y=shape.Y,W=shape.W,H=shape.H}}
                    for _,cover in ipairs(covered) do
                        local nextPieces={}
                        for _,piece in ipairs(pieces) do
                            local x1=math.max(piece.X,cover.X);local y1=math.max(piece.Y,cover.Y)
                            local x2=math.min(piece.X+piece.W,cover.X+cover.W)
                            local y2=math.min(piece.Y+piece.H,cover.Y+cover.H)
                            if x2<=x1 or y2<=y1 then nextPieces[#nextPieces+1]=piece
                            else
                                put(nextPieces,piece.X,piece.Y,piece.W,y1-piece.Y)
                                put(nextPieces,piece.X,y2,piece.W,piece.Y+piece.H-y2)
                                put(nextPieces,piece.X,y1,x1-piece.X,y2-y1)
                                put(nextPieces,x2,y1,piece.X+piece.W-x2,y2-y1)
                            end
                        end
                        pieces=nextPieces;if #pieces==0 then break end
                    end
                    -- Coalesce adjacent pieces of the same solid gradient strip.
                    -- This keeps clipping from multiplying native UI widgets.
                    local changed=true
                    while changed do
                        changed=false
                        for i=1,#pieces do
                            local a=pieces[i]
                            for j=i+1,#pieces do
                                local b=pieces[j]
                                local vertical=math.abs(a.X-b.X)<.00001 and math.abs(a.W-b.W)<.00001
                                    and (math.abs(a.Y+a.H-b.Y)<.00001 or math.abs(b.Y+b.H-a.Y)<.00001)
                                local horizontal=math.abs(a.Y-b.Y)<.00001 and math.abs(a.H-b.H)<.00001
                                    and (math.abs(a.X+a.W-b.X)<.00001 or math.abs(b.X+b.W-a.X)<.00001)
                                if vertical or horizontal then
                                    local x,y=math.min(a.X,b.X),math.min(a.Y,b.Y)
                                    a.W=math.max(a.X+a.W,b.X+b.W)-x
                                    a.H=math.max(a.Y+a.H,b.Y+b.H)-y;a.X=x;a.Y=y
                                    table.remove(pieces,j);changed=true;break
                                end
                            end
                            if changed then break end
                        end
                    end
                    for _,piece in ipairs(pieces) do
                        drawRect(piece.X,piece.Y,piece.W,piece.H,shape.C,shape.Z,shape.A)
                    end
                    covered[#covered+1]=shape
                end
                artwork=nil
            end
            local function sample(stops,t,opacity)
                t=math.max(0,math.min(1,t));local a,b,u
                if t<=.5 then a,b,u=stops[1],stops[2],t*2 else a,b,u=stops[2],stops[3],(t-.5)*2 end
                return color(a[1]+(b[1]-a[1])*u,a[2]+(b[2]-a[2])*u,a[3]+(b[3]-a[3])*u,opacity)
            end
            local function panel(x,y,ww,hh,cut,stops,z,columns,opacity)
                columns=math.min(columns,12) -- Static cached gradient geometry.
                for i=0,columns-1 do
                    local a=ww*i/columns;local b=ww*(i+1)/columns
                    local inset=math.max(0,cut-math.min(a,ww-b))
                    rect(x+a,y+inset,b-a,hh-inset*2,sample(stops,(i+.5)/columns,opacity),z,opacity)
                end
            end
            local function rail(x,y,ww,hh,stops,z,columns)
                columns=math.min(columns,12)
                for i=0,columns-1 do
                    rect(x+ww*i/columns,y,ww/columns,hh,sample(stops,(i+.5)/columns),z)
                end
            end
            local function line(ax,ay,bx,by,th,c,z)
                local dx,dy=bx-ax,by-ay
                local len=math.sqrt(dx*dx+dy*dy)
                if len<=0 then return end
                local angle
                if dx==0 then angle=dy>=0 and 90 or -90
                else angle=math.atan(dy/dx)*180/math.pi;if dx<0 then angle=angle+180 end end
                local w=drawRect((ax+bx-len)/2,(ay+by-th)/2,len,th,c,z,z>=7 and 1 or .5)
                w:SetRenderTransformPivot(vector(.5,.5));w:SetRenderAngle(angle)
            end
            local slate=import("SlateColor")
            local fontObject
            if slua and type(slua.loadObject)=="function" then
                local loaded,obj=pcall(slua.loadObject,"/Engine/EngineFonts/Roboto.Roboto")
                if loaded and valid(obj) then fontObject=obj end
            end
            local function style(w,size,c,bold)
                local font=member(w,"Font")
                if font then
                    if type(font)=="table" then local copy={};for k,v in pairs(font) do copy[k]=v end;font=copy end
                    font.Size=size
                    if fontObject then font.FontObject=fontObject;font.TypefaceFontName=bold and "Bold" or "Regular" end
                    if font.OutlineSettings then
                        local outline=font.OutlineSettings
                        if type(outline)=="table" then local copy={};for k,v in pairs(outline) do copy[k]=v end;outline=copy end
                        outline.OutlineSize=0;font.OutlineSettings=outline
                    end
                    w:SetFont(font)
                end
                w:SetColorAndOpacity(slate(c))
                pcall(function()w:SetShadowOffset(vector(0,0));w:SetShadowColorAndOpacity(color(0,0,0,0))end)
                pcall(function() w:SetAutoWrapText(true) end)
            end
            local function text(value,x,y,ww,hh,size,c,z,bold,center,dynamic)
                local w=make("TextBlock",d.Container);w:SetText(value);style(w,size,c,bold)
                visibility(w,passive);add(w,x,y,ww,hh,z,dynamic)
                if center then pcall(function() w:SetJustification(1) end) end
                return w
            end
            local frame={{4,13,29},{8,68,146},{14,126,255}}
            local bright={{57,104,163},{111,181,255},{195,225,255}}
            local edge={{1,5,13},{5,22,49},{8,58,122}}
            local body={{3,7,15},{7,20,39},{9,38,76}}
            local header={{2,7,17},{6,27,61},{9,72,157}}
            local gold={{13,47,92},{77,161,255},{13,88,181}}
            local white=color(255,255,255)
            local forest=color(231,243,255)
            local burgundy=color(192,221,255)
            -- Perimeter only: an opaque full-panel backing would destroy
            -- the requested body transparency even with alpha on the body.
            panel(6,6,W-12,H-12,10,body,2,24,.5)
            rail(13,0,W-26,6,frame,3,24)
            rail(13,H-6,W-26,6,frame,3,24)
            rect(0,13,6,H-26,color(4,13,29),3)
            rect(W-6,13,6,H-26,color(14,126,255),3)
            rail(13,1,W-26,1.5,bright,3,24)
            rail(13,H-3,W-26,1.5,edge,3,24)
            rect(1,13,1.5,H-26,color(68,134,211),3)
            rect(W-3,13,1.5,H-26,color(180,222,255),3)
            for _,s in ipairs({{1,13,13,1},{1,H-13,13,H-1}}) do line(s[1],s[2],s[3],s[4],2,color(91,159,239),3) end
            for _,s in ipairs({{W-13,1,W-1,13},{W-13,H-1,W-1,H-13}}) do line(s[1],s[2],s[3],s[4],2,color(154,211,255),3) end
            panel(10,10,W-20,65,16,gold,4,24,1)
            panel(13,13,W-26,59,14,header,5,32,1)
            if welcome then
                d.Title=text("Welcome to @UX_Official Lua mod",24,22,W-48,42,19,white,7,true,true)
                local pw=math.min(340,W-72);local px=(W-pw)/2
                panel(px,99,pw,51,12,gold,4,16)
                panel(px+3,102,pw-6,45,10,{{4,19,42},{13,68,132},{4,28,64}},5,20)
                d.Detail=text("Kill limit 8-10",px+16,109,pw-32,34,23,white,7,true,true)
                d.Hint=text("Play smart and avoid report",30,165,W-60,32,17,forest,7,true,true)
            else
                d.Title=text("Owner : riskibambela",22,15,W-44,25,15,white,7,true,true)
                text("LOGIN",22,45,W-44,21,12,white,7,true,true)
                line(W/2-118,56,W/2-47,56,1,color(224,242,255),7)
                line(W/2+47,56,W/2+118,56,1,color(224,242,255),7)
                text("LOGIN KEY",22,82,W-44,20,13,burgundy,7,true,false)
                rail(27,104,W-54,2,gold,4,24)
                rail(27,143,W-54,2,gold,4,24)
                rect(20,111,2,27,color(13,47,92),4)
                rect(W-22,111,2,27,color(13,88,181),4)
                line(20,111,27,104,2,color(77,161,255),4)
                line(W-27,104,W-20,111,2,color(77,161,255),4)
                line(20,138,27,145,2,color(77,161,255),4)
                line(W-27,145,W-20,138,2,color(77,161,255),4)
                d.Input=make("EditableTextBox",d.Container)
                d.Input:SetText(key or "")
                -- Input-specific native style; TextBlock-only methods stay unused.
                local fg=forest;local bg=color(3,7,15,0)
                local inputStyle=member(d.Input,"WidgetStyle")
                if inputStyle then
                    if type(inputStyle)=="table" then local copy={};for k,v in pairs(inputStyle) do copy[k]=v end;inputStyle=copy end
                    local inputFont=member(inputStyle,"Font")
                    if inputFont then
                        if type(inputFont)=="table" then local copy={};for k,v in pairs(inputFont) do copy[k]=v end;inputFont=copy end
                        inputFont.Size=17
                        if fontObject then inputFont.FontObject=fontObject;inputFont.TypefaceFontName="Regular" end
                        inputStyle.Font=inputFont
                    end
                    inputStyle.ForegroundColor=slate(fg);inputStyle.ReadOnlyForegroundColor=slate(fg)
                    for _,name in ipairs({"BackgroundImageNormal","BackgroundImageHovered","BackgroundImageFocused","BackgroundImageReadOnly"}) do
                        local brush=member(inputStyle,name)
                        if brush then
                            if type(brush)=="table" then local copy={};for k,v in pairs(brush) do copy[k]=v end;brush=copy end
                            brush.TintColor=slate(bg);inputStyle[name]=brush
                        end
                    end
                    d.Input.WidgetStyle=inputStyle
                else
                    local inputFont=member(d.Input,"Font")
                    if inputFont then
                        if type(inputFont)=="table" then local copy={};for k,v in pairs(inputFont) do copy[k]=v end;inputFont=copy end
                        inputFont.Size=17;d.Input.Font=inputFont
                    end
                    d.Input.ForegroundColor=fg;d.Input.BackgroundColor=bg
                end
                local setForeground=member(d.Input,"SetForegroundColor")
                if type(setForeground)=="function" then setForeground(d.Input,fg) end
                pcall(function() d.Input:SetHintText("Enter your key") end)
                visibility(d.Input,enums.Visible);add(d.Input,23,107,W-46,35,8,true)
                d.Hint=text("Your key is saved automatically",22,149,W-44,19,11,burgundy,7,false,false)
                d.Status=text(status or "Enter your key",22,170,W-44,23,11,burgundy,8,false,false,true)
            end
            local by=welcome and 212 or 201;local bh=welcome and 42 or 34
            local bw=welcome and 202 or 150
            -- Keep the single LOGIN button centered when GET KEY is removed.
            local bx=(W-bw)/2
            local button=make("Button",d.Container);d.Button=button
            panel(bx-4,by-3,bw+8,bh+6,9,gold,4,16)
            panel(bx,by,bw,bh,8,{{5,40,92},{10,93,192},{4,46,108}},5,16)
            pcall(function() button:SetBackgroundColor(color(255,255,255,0)) end)
            visibility(button,enums.Visible)
            local label=make("TextBlock",button);label:SetText(welcome and "OK" or "LOGIN");style(label,17,white,true);visibility(label,passive)
            local labelSlot=button:AddChild(label)
            pcall(function() labelSlot:SetHorizontalAlignment(2);labelSlot:SetVerticalAlignment(2) end)
            add(button,bx,by,bw,bh,9,true)
            d.Event=button.OnClicked
            d.Handle=d.Event:Add(function()
                if not d.Visible or d.Busy then return end
                if welcome then
                    destroy(d);d.Dismissed=true
                    local l=_G.LunarLoginRuntime;if l and l.WelcomeUI==d then l.WelcomeUI=nil;l.Dismissed=true;l.NeedsUpdate=false end
                    return
                end
                local okRead,k=pcall(function() return d.Input:GetText() end)
                if not okRead or type(k)~="string" then return end
                k=k:match("^%s*(.-)%s*$")
                if #k==0 or #k>512 then d.Status:SetText("Enter a valid key");return end
                if d.Submit then d.Submit(k) end
            end)
            renderArt()

        end)
        if not ok then UI.LastBuildError=tostring(buildError);destroy(d);return nil,"UI_BUILD_UNAVAILABLE" end
        UI.LastBuildError=nil
        d.Visible=true;return d
    end
    _G.LunarUIAssetCache=nil
    -- Hot UI upgrades retain the existing verified or pending license session.
    local existing=_G.LunarLoginRuntime
    if existing and existing.UIFactory and existing.UIFactory.Version~=UI.Version
        and existing.Scope==UXOfficialLicenseCore.Primitives.md5(UXOfficialLicenseConfig.url.."\0"..UXOfficialLicenseConfig.game.."\0"..UXOfficialLicenseConfig.secret) then
        local visibleWelcome=existing.WelcomeUI and existing.WelcomeUI.Visible
        if existing.DestroyUI then existing.DestroyUI() end
        existing.UIFactory.Build=UI.Build;existing.UIFactory.Version=UI.Version
        if visibleWelcome then existing.WelcomeShown=false end
        existing.NeedsUpdate=true
    end
    local function hex(s) return (s:gsub('.',function(c) return string.format('%02x',string.byte(c)) end)) end
    local function unhex(s)
        if type(s)~="string" or #s>1024 or #s%2~=0 or s:find('[^%x]') then return nil end
        return (s:gsub('..',function(v) return string.char(tonumber(v,16)) end))
    end
    local current=_G.LunarLoginRuntime
    -- Existing runtime survives character recreation and source reload in this process.
    local expectedScope=UXOfficialLicenseCore.Primitives.md5(UXOfficialLicenseConfig.url.."\0"..UXOfficialLicenseConfig.game.."\0"..UXOfficialLicenseConfig.secret)
    if not current or current.Scope~=expectedScope then
        if current and current.DestroyUI then current.DestroyUI() end
        local L={Authorized=false,Pending=false,AutoRestoring=false,NeedsUpdate=true,WelcomeShown=true,
            Key="",Seed="",Scope=expectedScope,StorageVersion=1,Status="Enter your key",Diagnostics={HTTP=0,DeviceReads=0}}
        _G.LunarLoginRuntime=L
        L.UIFactory=UI
        -- Identity is pinned independently of the feature-settings location.
        -- All IO is bounded and happens at startup/login, or a delayed save retry.
        local paths=g_UXOfficial_ESPSettingsPaths()
        for i,path in ipairs(paths) do paths[i]=path:gsub("UXOfficial_UMG_ESP_settings.lua$","UXOfficial_LOGIN_V7_settings.lua") end
        local function loginPath(featurePath)
            if type(featurePath)~="string" then return nil end
            local prefix=featurePath:match("^(.*[/\\])[^/\\]+$")
            return (prefix or "").."UXOfficial_LOGIN_V7_settings.lua"
        end
        local function identityPath(path)
            return path:gsub("UXOfficial_LOGIN_V7_settings%.lua$","UXOfficial_DEVICE_V1_settings.lua")
        end
        local function digest(key,seed)
            return UXOfficialLicenseCore.Primitives.md5("LUNAR-DEVICE-1\0"..L.Scope.."\0"..key.."\0"..seed)
        end
        local function readRecord(path,identity)
            if not (io and type(io.open)=="function") then return nil,"unreadable" end
            local ok,file,reason,code=pcall(io.open,path,"r")
            if not ok then return nil,"unreadable" end
            if not file then
                local text=type(reason)=="string" and reason:lower() or ""
                if reason==nil or code==2 or text:find("no such file",1,true)
                    or text:find("not found",1,true) or text:find("does not exist",1,true) then
                    return nil,"missing"
                end
                return nil,"unreadable"
            end
            local good,data=pcall(function() return file:read(4097) end)
            pcall(function() file:close() end)
            if not good or type(data)~="string" then return nil,"unreadable" end
            if #data>4096 then return nil,"invalid" end
            local scope=data:match('%f[%w_]Scope%s*=%s*"([%x]+)"')
            if scope and scope~=L.Scope then return nil,"other_scope" end
            if scope~=L.Scope then return nil,"invalid" end
            local key=unhex(data:match('%f[%w_]KeyHex%s*=%s*"([^"]*)"'))
            local seed=unhex(data:match('%f[%w_]SeedHex%s*=%s*"([^"]*)"'))
            if key==nil or seed==nil or #seed==0 or #seed>512 then return nil,"invalid" end
            local check=data:match('%f[%w_]Check%s*=%s*"([%x]+)"')
            local version=data:match('%f[%w_]Version%s*=%s*(%d+)')
            if identity or check or version then
                if version~="1" or check~=digest(key,seed) then return nil,"invalid" end
            end
            return {Key=key,Seed=seed,Path=path,Identity=identity,Checked=version=="1"},"valid"
        end
        local function candidates()
            local list,seen={},{}
            local function add(path)
                if type(path)=="string" and not seen[path] then seen[path]=true;list[#list+1]=path end
            end
            add(L.Path);add(L.PreferredPath)
            for _,path in ipairs(paths) do add(path) end
            return list
        end
        local function recover()
            if L.IdentityPinned then return true end
            local identities,legacy,issues={},{},{}
            local function collect(base,path,identity)
                local record,state=readRecord(path,identity)
                if record then
                    record.Base=base
                    local list=identity and identities or legacy;list[#list+1]=record
                elseif state=="invalid" or (state=="unreadable" and base==L.PreferredPath) then
                    issues[#issues+1]=state
                end
            end
            for _,base in ipairs(candidates()) do
                local device=identityPath(base)
                collect(base,device,true);collect(base,device..".bak",true)
                collect(base,base,false);collect(base,base..".bak",false)
            end
            local list=#identities>0 and identities or legacy
            local first=list[1]
            if first then
                for _,record in ipairs(list) do
                    if record.Seed~=first.Seed then
                        L.IdentityError="DEVICE_CACHE_CONFLICT";L.Diagnostics.Identity="conflict";return false
                    end
                end
                L.Seed=first.Seed;L.Key=first.Key;L.Path=first.Base
                if L.Key=="" then
                    for _,record in ipairs(list) do
                        if record.Key~="" then L.Key=record.Key;break end
                    end
                end
                -- A matching legacy copy can recover the key after a lost write.
                if L.Key=="" then
                    for _,record in ipairs(legacy) do
                        if record.Seed==L.Seed and record.Key~="" then L.Key=record.Key;break end
                    end
                end
                L.IdentityPinned=true;L.IdentityPersisted=true;L.HasIdentityRecord=first.Identity
                L.IdentityError=nil;L.Dirty=true
                L.Diagnostics.Identity=first.Identity and "restored" or "legacy_migration"
                return true
            end
            if #issues>0 then
                L.IdentityError="DEVICE_CACHE_RECOVERY_REQUIRED";L.Diagnostics.Identity="recovery_required";return false
            end
            L.IdentityError=nil;L.Diagnostics.Identity="new_install";return true
        end
        local function payload(key,seed)
            return 'return { Version = 1, Scope = "'..L.Scope..'", KeyHex = "'..hex(key)
                ..'", SeedHex = "'..hex(seed)..'", Check = "'..digest(key,seed)..'" }'
        end
        local function verifiedWrite(path,identity,key,seed,data)
            local current,state=readRecord(path,identity)
            if current and current.Checked and current.Seed==seed and current.Key==key then return true end
            if state=="unreadable" or state=="other_scope" then return false end
            if current and current.Seed~=seed and (identity or not L.HasIdentityRecord) then return false end
            local ok=g_UXOfficial_ESPWriteSettings(path,data)
            if not ok then return false end
            local result=readRecord(path,identity)
            return result~=nil and result.Checked and result.Seed==seed and result.Key==key
        end
        L.Save=function()
            if L.Seed=="" or L.IdentityError then return false end
            local key=L.AttemptKey or L.Key
            local data=payload(key,L.Seed)
            local preferred=candidates()
            for _,base in ipairs(preferred) do
                local device=identityPath(base)
                local old,oldState=readRecord(base,false)
                local current,currentState=readRecord(device,true)
                -- Never fork around an unreadable/conflicting saved identity.
                if oldState~="unreadable" and currentState~="unreadable"
                    and oldState~="other_scope" and currentState~="other_scope"
                    and (not old or old.Seed==L.Seed or L.HasIdentityRecord)
                    and (not current or current.Seed==L.Seed) then
                    local a=verifiedWrite(device,true,key,L.Seed,data)
                    local b=verifiedWrite(device..".bak",true,key,L.Seed,data)
                    local c=verifiedWrite(base,false,key,L.Seed,data)
                    local d=verifiedWrite(base..".bak",false,key,L.Seed,data)
                    if (a or b) and ((a and b) or c or d) then
                        L.Path=base;L.Key=key;L.IdentityPinned=true;L.IdentityPersisted=true;L.HasIdentityRecord=true
                        L.IdentityError=nil;L.Dirty=not (a and b and c and d)
                        L.SaveRetryAt=L.Dirty and (os.time()+30) or nil
                        L.SaveError=L.Dirty and "Device backup repair pending" or nil
                        L.Diagnostics.Identity=L.Dirty and "backup_pending" or "saved"
                        return true
                    end
                end
            end
            L.Dirty=true;L.SaveRetryAt=os.time()+30
            L.SaveError="Device cache could not be verified";L.Diagnostics.Identity="save_failed"
            return false
        end
        L.BindSettingsPath=function(featurePath)
            L.PreferredPath=loginPath(featurePath)
            -- Once recovered, neither the key nor seed is replaced by settings.
            if not L.IdentityPinned then recover() end
            if L.Seed~="" and not L.IdentityError and (L.Dirty or not L.IdentityPersisted) then L.Save() end
        end
        L.EnsureIdentity=function()
            if not L.IdentityPinned then
                L.Seed=""
                assert(recover(),L.IdentityError or "DEVICE_CACHE_RECOVERY_REQUIRED")
            end
            if L.Seed=="" then
                L.Diagnostics.DeviceReads=L.Diagnostics.DeviceReads+1
                local id=Client.GetPhoneDeviceID()
                assert(type(id)=="string" and #id>0 and #id<=512,"DEVICE_ID_UNAVAILABLE")
                L.Seed=id
            end
            local saved=L.Save()
            -- A readable previously stored identity stays usable on read-only
            -- storage. Backup repair must not invent or force a new device ID.
            assert(saved or L.IdentityPersisted,"DEVICE_CACHE_SAVE_FAILED")
        end
        recover()
        L.DestroyUI=function() destroy(L.LoginUI);destroy(L.WelcomeUI);L.LoginUI=nil;L.WelcomeUI=nil end
        local function wake()
            if _G.UXOfficialLogin and _G.UXOfficialLogin._Wake then _G.UXOfficialLogin._Wake() end
        end
        L.Core=UXOfficialLicenseCore
        L.Auth=UXOfficialLicenseCore.new(UXOfficialLicenseConfig,{
            clock=function() local t=os.time();return t,L.Scope end,
            wall=function() return os.time() end,
            serial=function(key)
                L.EnsureIdentity()
                return UXOfficialLicenseCore.Primitives.name_uuid('UXOfficial-LUA-V1\0'..key..'\0'..L.Seed)
            end,
            decode=function(raw) local json=require("common.json_util");return json.decode(raw) end,
            post=function(url,headers,body,callback,timeout)
                local http=ModuleManager.GetModule(ModuleManager.CommonModuleConfig.http_manager)
                L.Diagnostics.HTTP=L.Diagnostics.HTTP+1
                return http:Post(url,headers,body,nil,callback,timeout)
            end,
            status=function(message,phase)
                L.Status=message;L.Pending=phase=="pending"
                if phase~="pending" then L.AutoRestoring=false end
                if phase=="active" then
                    L.Authorized=true;L.Key=L.AttemptKey or L.Key;L.Save()
                    destroy(L.LoginUI);L.LoginUI=nil
                else L.Authorized=false end
                L.NeedsUpdate=true
                local d=L.LoginUI
                if d then
                    if d.StatusText~=message then d.Status:SetText(message);d.StatusText=message end
                    if d.Busy~=L.Pending then
                        d.Busy=L.Pending
                        pcall(function() d.Input:SetIsEnabled(not L.Pending);d.Button:SetIsEnabled(not L.Pending) end)
                    end
                end
                wake()
            end
        })
        L.Authorized=L.Auth.IsAuthorized()
        L.Login=function(key)
            if L.Authorized or L.Pending then return false end
            L.AttemptKey=type(key)=="string" and key:match("^%s*(.-)%s*$") or ""
            local ok,result=pcall(L.Auth.Login,L.AttemptKey)
            if not ok then L.Status="Login could not start";L.Pending=false;L.NeedsUpdate=true;wake();return false end
            return result
        end
        L.Logout=function()
            L.Auth.Logout();L.Authorized=false;L.DestroyUI();L.NeedsUpdate=true;wake()
        end
        L.Update=function()
            if L.Pending then L.Auth.Tick() end
            if L.Dirty and (not L.SaveRetryAt or os.time()>=L.SaveRetryAt or os.time()<L.SaveRetryAt-30) then L.Save() end
            if L.Authorized then
                -- Authorization success should go straight into the main script.
                -- Do not show the extra Welcome/OK confirmation panel.
                L.WelcomeShown=true
                if L.WelcomeUI then destroy(L.WelcomeUI);L.WelcomeUI=nil end
                L.NeedsUpdate=L.Dirty
                return
            end
            -- While a previously saved key is being revalidated online, keep the
            -- login panel hidden. If Worker rejects/fails, normal login UI appears.
            if L.AutoRestoring and L.Pending then
                L.NeedsUpdate=true
                return
            end
            local p=parent()
            if L.LoginUI and (not valid(L.LoginUI.Container) or p~=L.LoginUI.Parent) then destroy(L.LoginUI);L.LoginUI=nil end
            if not L.LoginUI then
                local d=UI.Build("login",L.Key,L.Status,L.Login)
                if d then
                    d.Busy=L.Pending;d.StatusText=L.Status;L.LoginUI=d
                    pcall(function() d.Input:SetIsEnabled(not L.Pending);d.Button:SetIsEnabled(not L.Pending) end)
                end
            end
            L.NeedsUpdate=true -- Half-second retry/readiness while locked only.
        end
    end
    _G.UXOfficialLicenseLogin=function(key) return _G.LunarLoginRuntime.Login(key) end
    _G.UXOfficialLicenseLogout=function() return _G.LunarLoginRuntime.Logout() end
    _G.UXOfficialLicenseStatus=function()
        local l=_G.LunarLoginRuntime
        return {authorized=l.Authorized,pending=l.Pending,message=l.Status,
            periodicRecheck=false,expiryCheckPolicy="login_only",saveOK=not l.Dirty,identityState=l.Diagnostics.Identity}
    end

end


local L=_G.LunarLoginRuntime
API.Runtime=L
local ticker
pcall(function() ticker=require("common.time_ticker") end)
local function dispatch()
    local authorized=L.Authorized==true
    for _,binding in pairs(API.Subscribers) do
        if binding.Last~=authorized then
            binding.Last=authorized
            local callback
            if authorized then callback=binding.OnAuthorized else callback=binding.OnLocked end
            if callback then
                local ok,why=pcall(callback,L.Status)
                if not ok then API.Errors=API.Errors+1;API.LastError=tostring(why) end
            end
        end
    end
end
local function update()
    if not API.Started or API.Stopped then return end
    local ok,why=pcall(L.Update)
    if not ok then API.Errors=API.Errors+1;API.LastError=tostring(why) end
    dispatch()
end
local schedule
schedule=function(delay)
    if API.Stopped or not API.Started or API.PendingTimer then return end
    if not ticker or type(ticker.AddTimerOnce)~="function" then API.LastError="TIMER_UNAVAILABLE";return end
    API.PendingTimer=true
    local ok,why=pcall(ticker.AddTimerOnce,delay,function()
        if API.Stopped or _G.UXOfficialLogin~=API then return end
        API.PendingTimer=false;update()
        if L.NeedsUpdate or L.Pending or L.Dirty then schedule(0.5) end
    end)
    if not ok then API.PendingTimer=false;API.Errors=API.Errors+1;API.LastError=tostring(why) end
end
API._Wake=function()
    if API.Started and not API.Stopped then schedule(0.01) end
end
function API.Start(options)
    if API.Stopped then return false,"MODULE_STOPPED" end
    options=options or {}
    if options.settingsPath then L.BindSettingsPath(options.settingsPath)
    elseif not API.StorageLocated then
        API.StorageLocated=true
        for _,suffix in ipairs({"UXOfficial_FEATURES_V3_settings.lua","UXOfficial_UMG_ESP_settings.lua"}) do
            for _,path in ipairs(g_UXOfficial_ESPSettingsPaths()) do
                path=path:gsub("UXOfficial_UMG_ESP_settings%.lua$",suffix)
                local ok,file=pcall(function()return io.open(path,"r")end)
                if ok and file then
                    local good,first=pcall(function()return file:read(1)end)
                    pcall(function()file:close()end)
                    if good and type(first)=="string" and first~="" then API.StoragePath=path;break end
                end
            end
            if API.StoragePath then break end
        end
        if API.StoragePath then L.BindSettingsPath(API.StoragePath) end
    end
    API.Started=true;L.NeedsUpdate=true
    if options.onAuthorized or options.onLocked then API.Bind(options.onAuthorized,options.onLocked) end
    -- Restore a previously saved Key automatically and revalidate it with Worker
    -- whenever this Lua module starts again. The saved device seed is unchanged;
    -- no new device identity is generated during session recovery.
    if not L.Authorized and not L.Pending
        and type(L.Key)=="string" and L.Key:match("^RISKI%-BAN%-%d%d%d%d$") then
        L.AutoRestoring=true
        local restored=L.Login(L.Key)
        if restored~=true and not L.Authorized and not L.Pending then
            L.AutoRestoring=false
        end
    end
    update();schedule(0.01)
    return true
end
function API.Bind(onAuthorized,onLocked)
    assert(type(onAuthorized)=="function" or type(onLocked)=="function","CALLBACK_REQUIRED")
    local handle={OnAuthorized=onAuthorized,OnLocked=onLocked,Last=nil}
    API.Subscribers[handle]=handle
    if API.Started then dispatch() end
    return function() API.Subscribers[handle]=nil end
end
function API.IsAuthorized() return not API.Stopped and L.Authorized==true end
function API.Login(key)
    if not API.Started then API.Start() end
    if API.Stopped then return false end
    local result=L.Login(key);API._Wake();return result
end
function API.Logout()
    if API.Stopped then return end
    L.Logout();dispatch();API._Wake()
end
function API.Status()
    return {authorized=API.IsAuthorized(),pending=L.Pending,message=L.Status,
        errors=API.Errors,lastError=API.LastError,endpoint="https://key.authapi.xyz/server"}
end
function API.Update() update() end
function API.Stop()
    if API.Stopped then return end
    -- Stop revokes the bound host before detaching its UI/timer. Existing device
    -- records remain untouched so the next load can recover the same serial.
    L.Logout();dispatch();API.Stopped=true;API.Started=false;L.DestroyUI()
    API.Subscribers={}
end

return API

end)()

-- Integrate the reference login API with the main script's existing feature gate.
-- Gameplay modules remain locked until the reference system reports authorization.
_G._Mod_Key_Verified = false
_G._Mod_Has_Injected_Successfully = false
_G._Mod_Inject_InFlight = false

local function _OnReferenceKeyAuthorized()
    _G._Mod_Key_Verified = true
    _G._Mod_Has_Injected_Successfully = true
    _G._Mod_Inject_InFlight = false
    local runtime = _G.LunarLoginRuntime
    if runtime then
        _G._GrowLicenseKey = runtime.Key or _G._GrowLicenseKey
        _G._GrowHWID = runtime.Seed or _G._GrowHWID
    end
    print("[LOADER] Reference Login Key authorized")
end

local function _OnReferenceKeyLocked()
    _G._Mod_Key_Verified = false
    _G._Mod_Has_Injected_Successfully = false
    _G._Mod_Inject_InFlight = false
end

local _loginStarted, _loginStartError = pcall(function()
    return embeddedLogin.Start({
        onAuthorized = _OnReferenceKeyAuthorized,
        onLocked = _OnReferenceKeyLocked
    })
end)

if not _loginStarted then
    _G._Mod_Key_Verified = false
    print("[LOADER] LOGIN SYSTEM ERROR: " .. tostring(_loginStartError))
elseif _loginStartError == false then
    print("[LOADER] LOGIN SYSTEM COULD NOT START")
end


local class = require("class")
local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
local CBRPlayerCharacterBase = class(CCharacterBase, nil, BRPlayerCharacterBase)
return require("combine_class").DeclareFeature(CBRPlayerCharacterBase, {
  {
    SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature"
  },
  {
    CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature"
  },
  {
    SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature"
  },
  {
    TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature"
  },
  {
    LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature"
  },
  {
    FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature"
  },
  {
    CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature"
  },
  {
    BuildSkateFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature"
  },
  {
    CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature"
  },
  {
    ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature"
  },
  {
    SpiderSenseFootprintFeature = "GameLua.Mod.Library.GamePlay.Feature.SpiderSenseFootprintFeature"
  },
  {
    GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature"
  }
}, "BRPlayerCharacterBase")
