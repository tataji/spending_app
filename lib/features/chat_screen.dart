import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../ai/assistant.dart';
import '../ai/gemma.dart';
import '../core/ledger_cubit.dart';
import 'widgets.dart';

class ChatScreen extends StatefulWidget{
  final GemmaEngine engine;
  final VoidCallback onSettings;
  const ChatScreen({super.key,required this.engine,required this.onSettings});
  @override State<ChatScreen> createState()=>_ChatScreenState();
}
class _ChatScreenState extends State<ChatScreen>{
  final messages=<({bool user,String text,String? trace})>[];
  final input=TextEditingController();
  final scroll=ScrollController();
  bool busy=false;
  bool? lastDemo;
  @override void dispose(){input.dispose();scroll.dispose();super.dispose();}
  Future<void> send(String text) async{
    final q=text.trim();if(q.isEmpty||busy)return;
    final ledger=context.read<LedgerCubit>().state;
    setState(()=>busy=true);
    messages.add((user:true,text:q,trace:null));input.clear();
    try{
      final response=await FinanceAssistant(widget.engine).ask(q,ledger.visible,ledger.demo?{}:ledger.budgets,DateTime.now());
      if(!mounted)return;
      setState(()=>messages.add((user:false,text:response.answer,trace:response.trace)));
    }catch(_){if(mounted)setState(()=>messages.add((user:false,text:'Unable to analyze this request. Try a specific spending question.',trace:null)));}
    finally{if(mounted){setState(()=>busy=false);WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.jumpTo(scroll.position.maxScrollExtent);});}}
  }
  @override Widget build(BuildContext context){
    final demo=context.watch<LedgerCubit>().state.demo;
    if(lastDemo!=null&&lastDemo!=demo)messages.clear();lastDemo=demo;
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(18,10,18,10),child:Row(children:[
        const CircleAvatar(radius:23,backgroundColor:mint,child:Icon(Icons.auto_awesome,color:Colors.white)),
        const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Money assistant',style:TextStyle(fontSize:23,fontWeight:FontWeight.w800)),
          muted(context,widget.engine.ready?'Gemma · on-device':'Offline rules · Gemma not installed'),
        ])),IconButton(onPressed:widget.onSettings,tooltip:'Manage Gemma',icon:const Icon(Icons.memory)),
      ])),
      Expanded(child:messages.isEmpty?ListView(padding:const EdgeInsets.all(18),children:[
        panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Ask about your money',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:8),
          const Text('I use your local ledger and verified calculations. No financial records go to a remote model.'),
          if(!widget.engine.ready)TextButton(onPressed:widget.onSettings,child:const Text('Install Gemma')),
        ])),
        section('Try asking'),
        ...['How much did I spend this month?','Compare my spending with last month','Show spending by category','Find recurring payments','What are my unusual expenses?','Forecast my month-end spending','How much did I spend on food last month?'].map((s)=>Padding(
          padding:const EdgeInsets.only(bottom:8),child:OutlinedButton(onPressed:()=>send(s),style:OutlinedButton.styleFrom(alignment:Alignment.centerLeft,padding:const EdgeInsets.all(14)),child:Text(s)))),
      ]):ListView.builder(controller:scroll,padding:const EdgeInsets.all(18),itemCount:messages.length,itemBuilder:(c,i){
        final m=messages[i];
        return Align(alignment:m.user?Alignment.centerRight:Alignment.centerLeft,child:Container(
          constraints:BoxConstraints(maxWidth:MediaQuery.of(context).size.width*.87),
          padding:const EdgeInsets.all(15),margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(
            color:m.user?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(18)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SelectableText(m.text),if(m.trace!=null)...[
            const SizedBox(height:8),muted(context,m.trace!),
          ]]),));
      })),
      if(busy)const LinearProgressIndicator(),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,14),child:Row(children:[
        Expanded(child:TextField(controller:input,maxLength:350,enabled:!busy,onSubmitted:send,decoration:const InputDecoration(hintText:'Ask about spending…',counterText:''))),
        const SizedBox(width:8),IconButton.filled(onPressed:busy?null:()=>send(input.text),icon:const Icon(Icons.arrow_upward_rounded),tooltip:'Ask'),
      ]))),
    ]);
  }
}
