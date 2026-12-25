import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/ledger_cubit.dart';
import '../ai/gemma.dart';
import '../ai/categorization_agent.dart';
import '../domain/transaction.dart';
import 'widgets.dart';

class TransactionScreen extends StatefulWidget {
  final VoidCallback onImport;
  final GemmaEngine engine;
  const TransactionScreen({super.key,required this.onImport,required this.engine});
  @override State<TransactionScreen> createState()=>_TransactionScreenState();
}
class _TransactionScreenState extends State<TransactionScreen>{
  String query='',filter='All';
  @override Widget build(BuildContext context){
    final rows=context.watch<LedgerCubit>().state.visible.where((r)=>
      (filter=='All'||r.category==filter) &&
      '${r.merchant} ${r.account} ${r.category}'.toLowerCase().contains(query.toLowerCase())).toList();
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(18,8,18,4),child:Row(children:[
        const Expanded(child:Text('Transactions',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800))),
        IconButton(onPressed:widget.onImport,icon:const Icon(Icons.add_circle_outline),tooltip:'Import'),
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:TextField(onChanged:(x)=>setState(()=>query=x),
        decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search merchant or account'))),
      SizedBox(height:55,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:18),
        children:['All',...categories].map((c)=>Padding(padding:const EdgeInsets.only(right:8),
          child:ChoiceChip(label:Text(c),selected:filter==c,onSelected:(_)=>setState(()=>filter=c)))).toList())),
      Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Align(alignment:Alignment.centerLeft,child:muted(context,'${rows.length} records'))),
      Expanded(child:rows.isEmpty?const Center(child:Text('No matching transactions.')):ListView.separated(
        padding:const EdgeInsets.fromLTRB(18,8,18,22),itemCount:rows.length,
        separatorBuilder:(_,__)=>const Divider(height:1),itemBuilder:(c,i)=>TransactionTile(rows[i],onTap:()=>detail(rows[i])))),
    ]);
  }
  Future<void> detail(Transaction row) async{
    final cubit=context.read<LedgerCubit>();
    String category=row.category;
    bool suggesting=false;
    String? suggestion;
    await showModalBottomSheet<void>(context:context,showDragHandle:true,isScrollControlled:true,builder:(c)=>StatefulBuilder(builder:(c,setLocal)=>Padding(
      padding:EdgeInsets.fromLTRB(24,12,24,24+MediaQuery.of(c).viewInsets.bottom),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(row.merchant,style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
        Text('${row.direction==Direction.debit?"Debit":"Credit"} · ${money(row.paise)}',style:const TextStyle(fontSize:20)),
        const SizedBox(height:14),Text('Date: ${dateKey(row.date)}\nAccount: ${row.account}\nSource: ${row.source}\nRecord: ${row.id.substring(0,10)}'),
        const SizedBox(height:12),DropdownButtonFormField<String>(key:ValueKey(category),initialValue:category,isExpanded:true,
          decoration:const InputDecoration(labelText:'Category'),items:categories.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
          onChanged:(v)=>setLocal(()=>category=v!)),
        TextButton.icon(onPressed:suggesting?null:()async{
          setLocal(()=>suggesting=true);
          final value=await CategorizationAgent(widget.engine).suggest(row);
          if(c.mounted)setLocal((){category=value;suggesting=false;suggestion='Suggested category only. Confirm before saving.';});
        },icon:const Icon(Icons.auto_awesome),label:Text(suggesting?'Finding category…':'Suggest category')),
        if(suggestion!=null)Text(suggestion!),
        const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton(onPressed:()async{
          await cubit.category(row,category);if(c.mounted)Navigator.pop(c);
        },child:const Text('Save category'))),
        TextButton.icon(onPressed:()async{
          if(await confirm(c,'Delete transaction?','This removes the local record only.')){
            await cubit.remove(row);if(c.mounted)Navigator.pop(c);
          }
        },icon:const Icon(Icons.delete_outline),label:const Text('Delete local record')),
      ]))));
  }
}
