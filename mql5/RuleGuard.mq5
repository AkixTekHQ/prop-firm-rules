//+------------------------------------------------------------------+
//|                                                    RuleGuard.mq5 |
//|                                                          AkixTek |
//|                             https://www.mql5.com/en/users/akixtek |
//+------------------------------------------------------------------+
#property copyright "AkixTek"
#property link      "https://www.mql5.com/en/users/akixtek"
#property version   "1.03"
#property description "Daily loss and maximum drawdown guard with a safety buffer."
#property description "Closes positions and pending orders when the equity floor is reached."
#property description "It never opens trades. Trading carries a high risk of loss."

#include <Trade\Trade.mqh>

//--- input parameters
input double InpInitialBalance = 0.0;   // Initial balance (0 = balance at first start)
input double InpDailyLossPct   = 5.0;   // Daily loss limit, % of day-start balance
input double InpMaxDDPct       = 10.0;  // Maximum drawdown limit, % of initial balance
input double InpBufferPct      = 1.0;   // Safety buffer, % points before the limit
input bool   InpTrailingDD     = false; // Maximum drawdown trails the equity high
input int    InpResetHour      = 0;     // Server hour of the daily reset (0-23)
input bool   InpCloseOnBreach  = true;  // Close positions and delete orders on breach
input bool   InpLockUntilReset = true;  // Keep the account flat until the daily reset
input ulong  InpMagicFilter    = 0;     // Magic number filter (0 = all positions)

//--- global variables
CTrade   ExtTrade;
string   ExtWarnName="RuleGuard_NotProtected";
string   ExtPrefix;
double   ExtDayStart;
double   ExtInitial;
double   ExtHighWater;
datetime ExtDayKey;
bool     ExtLocked;
datetime ExtLastSave;

//+------------------------------------------------------------------+
//| Name of a terminal global variable used to keep the state        |
//+------------------------------------------------------------------+
string StateName(const string name)
  {
   return(ExtPrefix+name);
  }
//+------------------------------------------------------------------+
//| Start of the daily window that contains the given time           |
//+------------------------------------------------------------------+
datetime DayKey(const datetime time)
  {
   MqlDateTime dt;
   TimeToStruct(time-InpResetHour*3600,dt);
   dt.hour=0;
   dt.min=0;
   dt.sec=0;
   return(StructToTime(dt));
  }
//+------------------------------------------------------------------+
//| Save the state so that a terminal restart does not reset the day |
//+------------------------------------------------------------------+
void SaveState()
  {
   GlobalVariableSet(StateName("day"),(double)ExtDayKey);
   GlobalVariableSet(StateName("daystart"),ExtDayStart);
   GlobalVariableSet(StateName("initial"),ExtInitial);
   GlobalVariableSet(StateName("high"),ExtHighWater);
   GlobalVariableSet(StateName("lock"),ExtLocked ? 1.0 : 0.0);
   ExtLastSave=TimeCurrent();
  }
//+------------------------------------------------------------------+
//| Read a saved value or return the default one                     |
//+------------------------------------------------------------------+
double LoadState(const string name,const double default_value)
  {
   if(GlobalVariableCheck(StateName(name)))
      return(GlobalVariableGet(StateName(name)));
   return(default_value);
  }
//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
//--- check the inputs
   if(InpDailyLossPct<=0.0 || InpMaxDDPct<=0.0 || InpBufferPct<0.0 ||
      InpBufferPct>=MathMin(InpDailyLossPct,InpMaxDDPct))
     {
      Print("Rule Guard: the buffer must be smaller than both limits, limits must be positive");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpResetHour<0 || InpResetHour>23)
     {
      Print("Rule Guard: the reset hour must be between 0 and 23");
      return(INIT_PARAMETERS_INCORRECT);
     }
//--- restore the state of this account
   ExtPrefix="RuleGuard_"+IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN))+"_";
   double balance=AccountInfoDouble(ACCOUNT_BALANCE);
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   ExtInitial=LoadState("initial",balance);
   if(InpInitialBalance>0.0)
      ExtInitial=InpInitialBalance;
   ExtHighWater=MathMax(LoadState("high",equity),equity);
   ExtDayKey=(datetime)LoadState("day",0.0);
   ExtDayStart=LoadState("daystart",balance);
   ExtLocked=(LoadState("lock",0.0)>0.0);
//--- check the account every second, also when there are no ticks
   EventSetTimer(1);
   CheckAccount();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   SaveState();
   Comment("");
   ObjectDelete(0,ExtWarnName);
  }
//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   CheckAccount();
  }
//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
   CheckAccount();
  }
//+------------------------------------------------------------------+
//| True if the magic number passes the filter                       |
//+------------------------------------------------------------------+
bool IsManaged(const ulong magic)
  {
   return(InpMagicFilter==0 || magic==InpMagicFilter);
  }
//+------------------------------------------------------------------+
//| Close managed positions and delete managed pending orders        |
//+------------------------------------------------------------------+
void CloseAll()
  {
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !IsManaged((ulong)PositionGetInteger(POSITION_MAGIC)))
         continue;
      if(!ExtTrade.PositionClose(ticket))
         PrintFormat("Rule Guard: closing position #%I64u failed, retcode %u",ticket,ExtTrade.ResultRetcode());
     }
   for(int i=OrdersTotal()-1; i>=0; i--)
     {
      ulong ticket=OrderGetTicket(i);
      if(ticket==0 || !IsManaged((ulong)OrderGetInteger(ORDER_MAGIC)))
         continue;
      if(!ExtTrade.OrderDelete(ticket))
         PrintFormat("Rule Guard: deleting order #%I64u failed, retcode %u",ticket,ExtTrade.ResultRetcode());
     }
  }
//+------------------------------------------------------------------+
//| True if there is at least one managed position or pending order  |
//+------------------------------------------------------------------+
bool HasExposure()
  {
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket!=0 && IsManaged((ulong)PositionGetInteger(POSITION_MAGIC)))
         return(true);
     }
   for(int i=OrdersTotal()-1; i>=0; i--)
     {
      ulong ticket=OrderGetTicket(i);
      if(ticket!=0 && IsManaged((ulong)OrderGetInteger(ORDER_MAGIC)))
         return(true);
     }
   return(false);
  }
//+------------------------------------------------------------------+
//| Why positions cannot be closed now ("" = trading is allowed).    |
//| Used for warnings only: the guard always keeps trying to close   |
//+------------------------------------------------------------------+
string NoTradeReason()
  {
   if(MQLInfoInteger(MQL_TESTER))
      return("");
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
      return("no connection to the broker");
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      return("Algo Trading is OFF");
   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
      return("Allow Algo Trading is off for this EA");
   if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
      return("trading is disabled on this account");
   if(!AccountInfoInteger(ACCOUNT_TRADE_EXPERT))
      return("the broker blocks EAs on this account");
   return("");
  }
//+------------------------------------------------------------------+
//| Red label on the chart and one alert after 5 seconds             |
//+------------------------------------------------------------------+
void ShowProtection(const string reason)
  {
   static datetime since=0;
   static bool     alerted=false;
   if(reason=="")
     {
      if(ObjectFind(0,ExtWarnName)>=0)
        {
         ObjectDelete(0,ExtWarnName);
         ChartRedraw();
        }
      since=0;
      alerted=false;
      return;
     }
   if(ObjectFind(0,ExtWarnName)<0)
     {
      ObjectCreate(0,ExtWarnName,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_ANCHOR,ANCHOR_RIGHT_UPPER);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_XDISTANCE,10);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_YDISTANCE,40);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_COLOR,clrRed);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_FONTSIZE,14);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,ExtWarnName,OBJPROP_HIDDEN,true);
     }
   ObjectSetString(0,ExtWarnName,OBJPROP_TEXT,"NOT PROTECTED: "+reason);
   ChartRedraw();
   if(since==0)
      since=TimeLocal();
   if(!alerted && TimeLocal()-since>=5)
     {
      alerted=true;
      Alert("Rule Guard: NOT PROTECTED, ",reason);
     }
  }
//+------------------------------------------------------------------+
//| Main check: compare equity with both floors and act on a breach  |
//+------------------------------------------------------------------+
void CheckAccount()
  {
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double balance=AccountInfoDouble(ACCOUNT_BALANCE);
//--- new daily window: take the balance as the day start and unlock
   datetime day_key=DayKey(TimeCurrent());
   if(day_key!=ExtDayKey)
     {
      ExtDayKey=day_key;
      ExtDayStart=balance;
      ExtLocked=false;
      SaveState();
     }
   if(equity>ExtHighWater)
      ExtHighWater=equity;
//--- floors = firm limit minus the safety buffer
   double daily_floor=ExtDayStart*(1.0-(InpDailyLossPct-InpBufferPct)/100.0);
   double dd_base=InpTrailingDD ? ExtHighWater : ExtInitial;
   double dd_floor=dd_base*(1.0-(InpMaxDDPct-InpBufferPct)/100.0);
   bool daily_breach=(equity<=daily_floor);
   bool dd_breach=(equity<=dd_floor);
//--- first breach of the day: lock and notify
   if((daily_breach || dd_breach) && !ExtLocked)
     {
      ExtLocked=true;
      PrintFormat("Rule Guard: %s floor reached (equity %.2f, daily floor %.2f, drawdown floor %.2f)",
                  daily_breach ? "daily loss" : "maximum drawdown",equity,daily_floor,dd_floor);
      Alert("Rule Guard: ",daily_breach ? "daily loss" : "maximum drawdown"," floor reached");
      SaveState();
     }
//--- while locked, keep the account flat
   if(ExtLocked && InpCloseOnBreach && (InpLockUntilReset || daily_breach || dd_breach) && HasExposure())
      CloseAll();
   if(ExtLocked && !InpLockUntilReset && !daily_breach && !dd_breach)
      ExtLocked=false;
//--- status on the chart
   string reason=NoTradeReason();
   ShowProtection(reason);
   string status=ExtLocked ? "LOCKED" : "OK";
   if(reason!="")
      status="NOT PROTECTED ("+reason+")"+(ExtLocked ? " | LOCKED" : "");
   Comment("Rule Guard\n",
           "Status: ",status,"\n",
           StringFormat("Equity %.2f | Daily floor %.2f (room %.2f)\n",equity,daily_floor,equity-daily_floor),
           StringFormat("Drawdown floor %.2f (room %.2f)\n",dd_floor,equity-dd_floor));
//--- save the state every 30 seconds
   if(TimeCurrent()-ExtLastSave>=30)
      SaveState();
  }
//+------------------------------------------------------------------+
