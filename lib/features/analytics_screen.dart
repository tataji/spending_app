import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/ledger_cubit.dart';
import '../domain/analytics.dart';
import '../domain/transaction.dart';
import 'widgets.dart';

class AnalyticsScreen extends StatelessWidget{
  const AnalyticsScreen({super.key});
  @override Widget build(BuildContext context){
    final state=context.watch<LedgerCubit>().state,s=Spending(state.visible),now=DateTime.now();
    final p=Period.month(now),last=Period.month(now,-1),current=s.expense(p),prior=s.expense(last);
    final recurring=s.recurring(),unusual=s.anomalies(p),estimate=s.forecast(now),group=s.grouped(p);
    return ListView(padding:const EdgeInsets.fromLTRB(18,10,18,24),children:[
      const Text('Spending analytics',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800)),
      muted(context,'${p.label} · based on imported data'),
      section('Month-to-month'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        metric('This month',money(current)),metric('Last month',money(prior)),
        const Divider(),metric('Difference',money(current-prior)),
        muted(context,'This month may be partial.'),
      ])),
      section('Budgets',action:TextButton.icon(onPressed:state.demo?null:()=>editBudget(context),icon:const Icon(Icons.add),label:const Text('Set budget'))),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(state.demo)const Text('Budget editing is disabled in demo mode.'),
        if(state.budgets.isEmpty)const Text('No category budgets yet.'),
        if(!state.demo)...state.budgets.entries.map((e){
          final spent=group[e.key]??0,ratio=spent/e.value;
          return Padding(padding:const EdgeInsets.symmetric(vertical:9),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[Expanded(child:Text(e.key)),Text('${money(spent)} / ${money(e.value)}')]),
            const SizedBox(height:7),LinearProgressIndicator(value:ratio.clamp(0.0,1.0).toDouble(),color:ratio>1?Colors.redAccent:mint,borderRadius:BorderRadius.circular(4)),
            if(ratio>1)const Text('Over budget',style:TextStyle(color:Colors.redAccent)),
          ]));
        }),
      ])),
      section('Month-end forecast'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(estimate==null?'Insufficient history':money(estimate),style:const TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
        muted(context,'Simple blend of last month and current daily run rate, not a guarantee.'),
      ])),
      section('Possible recurring payments'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(recurring.isEmpty)const Text('Need three similar monthly payments to identify a pattern.'),
        ...recurring.entries.map((e)=>metric(e.key,'${money(e.value)} / mo')),
        if(recurring.isNotEmpty)muted(context,'Potential recurring expenses, not confirmed subscriptions.'),
      ])),
      section('Unusual expenses'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(unusual.isEmpty)const Text('No flags or insufficient prior history.'),
        ...unusual.map((t)=>metric(t.merchant,money(t.paise))),
        muted(context,'Flags use historical spending thresholds; they are not confirmed fraud.'),
      ])),
    ]);
  }
  Widget metric(String label,String value)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[
    Expanded(child:Text(label)),Text(value,style:const TextStyle(fontWeight:FontWeight.w700)),
  ]));
  Future<void> editBudget(BuildContext context) async {
    final cubit=context.read<LedgerCubit>();
    final choices=categories.where((v)=>!['Income','Refund','Transfer','Investments'].contains(v)).toList();
    String category=choices.first;
    final controller=TextEditingController();
    final result=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setLocal)=>AlertDialog(
      title:const Text('Monthly category budget'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<String>(initialValue:category,isExpanded:true,items:choices.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
          onChanged:(v)=>setLocal(()=>category=v!)),
        TextField(controller:controller,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'INR (0 removes budget)')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Save'))])));
    if(result==true&&context.mounted){
      try{final amount=parsePaise(controller.text);if(amount<0)throw const FormatException();await cubit.budget(category,amount);}
      catch(_){if(context.mounted)notify(context,'Enter a valid non-negative INR amount.');}
    }
    controller.dispose();
  }
}
