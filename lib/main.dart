import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:pdfrx/pdfrx.dart';
import 'ai/gemma.dart';
import 'core/ledger_cubit.dart';
import 'data/gmail_service.dart';
import 'data/ledger.dart';
import 'features/analytics_screen.dart';
import 'features/chat_screen.dart';
import 'features/dashboard.dart';
import 'features/import_screen.dart';
import 'features/settings.dart';
import 'features/transactions.dart';
import 'features/widgets.dart';

Future<void> main() async{
  WidgetsFlutterBinding.ensureInitialized();
  final engine=GemmaEngine();
  try{await engine.initialize();}catch(_){}
  try{
    await pdfrxFlutterInitialize();
    final ledger=await Ledger.open();
    const secure=FlutterSecureStorage();
    final locked=(await secure.read(key:'lock-at-launch'))=='yes';
    final cubit=LedgerCubit(ledger);
    await cubit.refresh();
    runApp(BlocProvider.value(value:cubit,child:SpendMindApp(engine:engine,locked:locked)));
  }catch(_){
    runApp(const MaterialApp(home:Scaffold(body:Center(child:Padding(padding:EdgeInsets.all(24),child:Text('SpendMind could not open secure storage. Data has not been reset. Check device authentication and native SQLCipher installation.'))))));
  }
}
class SpendMindApp extends StatefulWidget{
  final GemmaEngine engine;
  final bool locked;
  const SpendMindApp({super.key,required this.engine,required this.locked});
  @override State<SpendMindApp> createState()=>_SpendMindAppState();
}
class _SpendMindAppState extends State<SpendMindApp>{
  late bool lockPref=widget.locked,locked=widget.locked;
  bool authenticating=false;
  final gmail=GmailService();
  int page=0;
  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,title:'SpendMind AI',themeMode:ThemeMode.system,
    theme:_theme(Brightness.light),darkTheme:_theme(Brightness.dark),
    home:Builder(builder:(context){
      if(locked)return Scaffold(body:Center(child:Padding(padding:const EdgeInsets.all(30),child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.lock_outline,size:54,color:mint),const SizedBox(height:18),
        const Text('SpendMind is locked',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
        const SizedBox(height:12),FilledButton(onPressed:authenticating?null:()async{
          setState(()=>authenticating=true);
          try{if(await LocalAuthentication().authenticate(localizedReason:'Unlock your private financial ledger'))setState(()=>locked=false);}
          catch(_){if(context.mounted)notify(context,'Authentication unavailable.');}
          finally{if(mounted)setState(()=>authenticating=false);}
        },child:const Text('Unlock')),
      ]))));
      final state=context.watch<LedgerCubit>().state;
      void navigate(int i)=>setState(()=>page=i);
      void openImport()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ImportScreen(gmail:gmail)));
      final screens=[
        Dashboard(onImport:openImport,onAssistant:()=>navigate(3),onTransactions:()=>navigate(1)),
        TransactionScreen(onImport:openImport,engine:widget.engine),
        const AnalyticsScreen(),
        ChatScreen(engine:widget.engine,onSettings:()=>navigate(4)),
        SettingsScreen(engine:widget.engine,gmail:gmail,lockedOnLaunch:lockPref,
          onLockPreference:(v)=>setState(()=>lockPref=v),onLock:()=>setState(()=>locked=true)),
      ];
      // Keeping one screen mounted avoids background inference, hidden private chat and double model loads.
      return Scaffold(appBar:AppBar(title:Row(children:[
        Container(height:35,width:35,decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.account_balance_wallet_outlined,color:Colors.white,size:21)),
        const SizedBox(width:10),const Text('spendmind',style:TextStyle(fontWeight:FontWeight.w800,letterSpacing:-.6)),
      ]),actions:[if(state.demo)TextButton(onPressed:()=>context.read<LedgerCubit>().toggleDemo(false),child:const Text('Exit demo')),
        if(!state.demo)const Padding(padding:EdgeInsets.only(right:16),child:Icon(Icons.shield_outlined,color:mint))]),
        body:SafeArea(bottom:false,child:screens[page]),
        bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:navigate,destinations:const[
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home_rounded),label:'Home'),
          NavigationDestination(icon:Icon(Icons.receipt_long_outlined),label:'Activity'),
          NavigationDestination(icon:Icon(Icons.bar_chart_rounded),label:'Analytics'),
          NavigationDestination(icon:Icon(Icons.auto_awesome_outlined),label:'Assistant'),
          NavigationDestination(icon:Icon(Icons.settings_outlined),label:'Settings'),
        ]));
    }),
  );
  ThemeData _theme(Brightness brightness){
    final colors=ColorScheme.fromSeed(seedColor:mint,brightness:brightness);
    return ThemeData(useMaterial3:true,colorScheme:colors,scaffoldBackgroundColor:brightness==Brightness.light?const Color(0xfff3f7f5):const Color(0xff111b1a),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:colors.surface,border:OutlineInputBorder(borderSide:BorderSide.none,borderRadius:BorderRadius.circular(14)),contentPadding:const EdgeInsets.all(14)),
      appBarTheme:AppBarTheme(backgroundColor:brightness==Brightness.light?const Color(0xfff3f7f5):const Color(0xff111b1a),surfaceTintColor:Colors.transparent),
      navigationBarTheme:NavigationBarThemeData(backgroundColor:colors.surface,indicatorColor:colors.primaryContainer,labelTextStyle:const WidgetStatePropertyAll(TextStyle(fontSize:11,fontWeight:FontWeight.w600))),
      filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:14,horizontal:18),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)))));
  }
}
