import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../core/ledger_cubit.dart';
import '../domain/analytics.dart';
import '../domain/transaction.dart';
import 'widgets.dart';

class Dashboard extends StatefulWidget{
  final VoidCallback onImport, onAssistant, onTransactions;
  const Dashboard({super.key,required this.onImport,required this.onAssistant,required this.onTransactions});
  @override State<Dashboard> createState()=>_DashboardState();
}
class _DashboardState extends State<Dashboard>{
  int offset=0;
  @override Widget build(BuildContext context){
    final state=context.watch<LedgerCubit>().state;
    final now=DateTime.now(),p=Period.month(now,offset);
    final s=Spending(state.visible),expenses=s.expense(p),income=s.income(p);
    final net=s.net(p),group=s.grouped(p);
    final rows=s.between(p);
    final months=List.generate(6,(i)=>Period.month(p.start,i-5));
    final values=months.map(s.expense).toList();
    final max=values.fold<int>(1,(a,b)=>a>b?a:b);
    return ListView(padding:const EdgeInsets.fromLTRB(18,8,18,28),children:[
      Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(state.demo?'Demo overview':'Your money, in focus',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w800)),
        muted(context,state.demo?'Synthetic records only':'Private spending overview'),
      ])),IconButton(onPressed:widget.onImport,icon:const Icon(Icons.add_circle_outline_rounded),tooltip:'Import transactions')]),
      if(state.visible.isEmpty) ...[
        const SizedBox(height:12),
        panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Icon(Icons.account_balance_wallet_outlined,size:32,color:mint),
          const SizedBox(height:10),const Text('Start with your transactions',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
          const Text('Import a bank statement or connect Gmail. Nothing is uploaded to an AI service.'),
          const SizedBox(height:12),Wrap(spacing:8,runSpacing:8,children:[
            FilledButton(onPressed:widget.onImport,child:const Text('Import data')),
            OutlinedButton(onPressed:()=>context.read<LedgerCubit>().toggleDemo(true),child:const Text('Try sample data')),
          ]),
        ])),
      ],
      const SizedBox(height:16),
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        IconButton(onPressed:()=>setState(()=>offset--),icon:const Icon(Icons.chevron_left)),
        Text(DateFormat('MMMM yyyy').format(p.start),style:const TextStyle(fontWeight:FontWeight.w700)),
        IconButton(onPressed:offset<0?()=>setState(()=>offset++):null,icon:const Icon(Icons.chevron_right)),
      ]),
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(
        borderRadius:BorderRadius.circular(24),gradient:const LinearGradient(colors:[navy,Color(0xff126f64)],begin:Alignment.topLeft,end:Alignment.bottomRight)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Row(children:[Icon(Icons.shield_outlined,size:17,color:Color(0xffa8dfcf)),SizedBox(width:8),Text('OPERATING SURPLUS',style:TextStyle(color:Color(0xffc1e0d9),fontSize:12,letterSpacing:1))]),
          const SizedBox(height:10),FittedBox(fit:BoxFit.scaleDown,child:Text(money(net),style:const TextStyle(fontSize:35,color:Colors.white,fontWeight:FontWeight.w800))),
          const SizedBox(height:8),Text('${rows.length} imported transactions · ${money(s.refunds(p))} refunds',style:const TextStyle(color:Color(0xffc1e0d9),fontSize:12)),
          const Padding(padding:EdgeInsets.symmetric(vertical:15),child:Divider(color:Colors.white24)),
          Row(children:[
            Expanded(child:_heroMetric('Income',money(income),Icons.call_received_rounded)),
            Expanded(child:_heroMetric('Expenses',money(expenses),Icons.call_made_rounded)),
          ]),
        ])),
      section('Spending trend'),
      panel(context,Column(children:[
        Row(crossAxisAlignment:CrossAxisAlignment.end,children:List.generate(6,(i)=>Expanded(child:Padding(
          padding:const EdgeInsets.symmetric(horizontal:5),child:Column(children:[
            FittedBox(child:Text(values[i]==0?'—':'${(values[i]/100000).toStringAsFixed(0)}k',style:const TextStyle(fontSize:10))),
            const SizedBox(height:6),Container(height:110,alignment:Alignment.bottomCenter,child:FractionallySizedBox(
              heightFactor:(values[i]==0)?0.015:values[i]/max,widthFactor:.83,child:DecoratedBox(decoration:BoxDecoration(color:i==5?mint:mint.withValues(alpha:.28),borderRadius:BorderRadius.circular(5))))),
            const SizedBox(height:8),Text(DateFormat('MMM').format(months[i].start),style:const TextStyle(fontSize:11)),
          ]))))),
        const SizedBox(height:8),muted(context,'Gross expenses · imported data only'),
      ])),
      section('Where it goes'),
      panel(context,group.isEmpty?const Text('No expense records for this month.'):Column(children:[
        ClipRRect(borderRadius:BorderRadius.circular(7),child:Row(children:group.entries.toList().asMap().entries.map((e)=>
          Expanded(flex:e.value.value,child:Container(height:17,color:chartColors[e.key%chartColors.length]))).toList())),
        const SizedBox(height:16),
        ...group.entries.take(6).toList().asMap().entries.map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(children:[
          Container(width:10,height:10,decoration:BoxDecoration(shape:BoxShape.circle,color:chartColors[e.key%chartColors.length])),
          const SizedBox(width:10),Expanded(child:Text(e.value.key)),Text(money(e.value.value),style:const TextStyle(fontWeight:FontWeight.bold)),
        ]))),
      ])),
      section('Local insights'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Icon(Icons.auto_awesome,color:mint),const SizedBox(width:8),Expanded(child:Text(group.isEmpty?'Ready when you are':'${group.keys.first} leads spending',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)))]),
        const SizedBox(height:8),Text(group.isEmpty?'Ask about expenses, merchants or budgets after importing transactions.':'${money(group.values.first)} in ${group.keys.first.toLowerCase()} this period. Based only on imported records.'),
        TextButton(onPressed:widget.onAssistant,child:const Text('Ask your private assistant')),
      ])),
      section('Recent transactions',action:TextButton(onPressed:widget.onTransactions,child:const Text('View all'))),
      if(rows.isEmpty)muted(context,'No transactions this month.'),
      ...rows.take(5).map((r)=>TransactionTile(r)),
      const SizedBox(height:12),if(s.otherCredits(p)>0)muted(context,'Unclassified / other credits: ${money(s.otherCredits(p))}. Review these in Activity.'),muted(context,'Surplus = income + refunds − gross expenses. Transfers and investment outflows are excluded from expense totals. Other credits not classified as income or refunds are excluded from surplus. Review categories for accuracy.'),
    ]);
  }
  Widget _heroMetric(String label,String value,IconData icon)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Icon(icon,color:Colors.white70,size:16),const SizedBox(width:6),Text(label,style:const TextStyle(color:Colors.white70))]),
    const SizedBox(height:6),FittedBox(fit:BoxFit.scaleDown,child:Text(value,style:const TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.bold))),
  ]);
}
