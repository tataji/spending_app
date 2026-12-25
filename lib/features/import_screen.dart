import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';
import '../core/ledger_cubit.dart';
import '../data/gmail_service.dart';
import '../data/parsers.dart';
import '../data/statement_service.dart';
import '../domain/transaction.dart';
import 'widgets.dart';

class ImportScreen extends StatefulWidget{
  final GmailService gmail;
  const ImportScreen({super.key,required this.gmail});
  @override State<ImportScreen> createState()=>_ImportScreenState();
}
class _ImportScreenState extends State<ImportScreen>{
  final account=TextEditingController(text:'My bank'),sender=TextEditingController();
  bool busy=false;
  @override void dispose(){account.dispose();sender.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final demo=context.watch<LedgerCubit>().state.demo;
    return Scaffold(appBar:AppBar(title:const Text('Add financial data')),body:ListView(padding:const EdgeInsets.all(18),children:[
      const Text('Import securely',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800)),
      muted(context,'Financial analysis stays on your phone. Review records before saving.'),
      if(demo)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Switch off demo mode to import real transactions.')),
      const SizedBox(height:18),TextField(controller:account,maxLength:40,decoration:const InputDecoration(labelText:'Account alias',hintText:'e.g. HDFC savings')),
      section('Bank statement'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Icon(Icons.description_outlined,color:mint,size:30),const SizedBox(height:8),
        const Text('PDF, CSV or text',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        const Text('CSV is recommended. Text PDFs must contain an explicit debit or credit marker. Passwords are used only to open the document.'),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:busy||demo?null:importFile,icon:const Icon(Icons.folder_open),label:const Text('Choose statement'))),
      ])),
      section('Gmail alerts'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Icon(Icons.mail_outline,color:mint,size:30),const SizedBox(height:8),
        const Text('Read-only email sync',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        const Text('Search the past 90 days of transaction alerts from one exact sender. Gmail access requires your consent and developer OAuth setup.'),
        const SizedBox(height:12),TextField(controller:sender,keyboardType:TextInputType.emailAddress,
          decoration:const InputDecoration(labelText:'Bank alert sender email')),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.tonalIcon(
          onPressed:busy||demo?null:sync,icon:const Icon(Icons.sync),label:const Text('Connect & preview alerts'))),
      ])),
      section('Manual entry'),OutlinedButton.icon(onPressed:busy||demo?null:manual,icon:const Icon(Icons.add),label:const Text('Add transaction')),
      if(busy)const Padding(padding:EdgeInsets.all(20),child:LinearProgressIndicator()),
    ]));
  }
  String get alias=>account.text.trim().isEmpty?'My bank':account.text.trim();
  Future<void> importFile() async{
    setState(()=>busy=true);
    try{
      final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['csv','pdf','txt'],withData:false);
      final path=result?.files.single.path;if(path==null||!mounted)return;
      String? password;
      if(path.toLowerCase().endsWith('.pdf')){
        password=await askText(context,'PDF password','Leave empty if not protected',secret:true);
        if(password==null)return;
      }
      final batch=await readStatement(path,alias,password:password);
      if(mounted)await review(batch);
    }catch(_){if(mounted)notify(context,'Could not open statement. Check the file, password and supported format.');}
    finally{try{await FilePicker.platform.clearTemporaryFiles();}catch(_){}if(mounted)setState(()=>busy=false);}
  }
  Future<void> sync() async{
    if(!await confirm(context,'Authorize Gmail access?','SpendMind requests Gmail read-only access. It searches only the sender and recent transaction-alert subjects you enter. Google grants broader read-only mailbox scope; no data is sent to an AI service.'))return;
    if(!mounted)return;
    setState(()=>busy=true);
    try{
      final batch=await widget.gmail.sync(sender.text,alias);
      if(mounted)await review(batch);
    }catch(error){if(mounted)notify(context,gmailErrorMessage(error));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> manual() async{
    final row=await editRecord(context,null,alias);
    if(row!=null&&mounted)await review(ImportBatch([row],[]));
  }
  Future<void> review(ImportBatch batch) async{
    final cubit=context.read<LedgerCubit>();
    final existing=cubit.state.rows.where((r)=>r.source!='demo').toList();
    final selected=await Navigator.push<List<Transaction>>(context,MaterialPageRoute(builder:(_)=>ReviewScreen(batch:batch,existing:existing)));
    if(selected!=null&&selected.isNotEmpty&&mounted){
      await cubit.add(selected);
      if(mounted)notify(context,'Reviewed records saved to the encrypted ledger.');
    }
  }
}

Future<Transaction?> editRecord(BuildContext context,Transaction? original,String account) async{
  final merchant=TextEditingController(text:original?.merchant??'');
  final amount=TextEditingController(text:original==null?'':(original.paise/100).toStringAsFixed(2));
  final date=TextEditingController(text:dateKey(original?.date??DateTime.now()));
  Direction direction=original?.direction??Direction.debit;
  String category=original?.category??'Other';
  String? error;
  final result=await showDialog<Transaction>(context:context,builder:(c)=>StatefulBuilder(builder:(c,local)=>AlertDialog(
    title:Text(original==null?'Manual transaction':'Review transaction'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:merchant,decoration:const InputDecoration(labelText:'Merchant / description')),
      TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Amount (INR)')),
      TextField(controller:date,decoration:const InputDecoration(labelText:'Date (YYYY-MM-DD)')),
      DropdownButtonFormField<Direction>(initialValue:direction,items:Direction.values.map((d)=>DropdownMenuItem(value:d,child:Text(d.name))).toList(),onChanged:(d)=>local(()=>direction=d!)),
      DropdownButtonFormField<String>(initialValue:category,isExpanded:true,items:categories.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(v)=>local(()=>category=v!)),
      if(error!=null)Text(error!,style:const TextStyle(color:Colors.red)),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
      FilledButton(onPressed:(){
        try{
          final p=parsePaise(amount.text),day=parseBankDate(date.text),name=mask(merchant.text);
          if(p<=0||p>99999999999999||name.isEmpty)throw const FormatException();
          final id=original?.id??digest('manual|${DateTime.now().microsecondsSinceEpoch}|$account|$p');
          final row=Transaction(id:id,merchant:name,category:category,source:original?.source??'manual',
            account:mask(account),sourceKey:original?.sourceKey??id,date:day,paise:p,direction:direction);
          Navigator.pop(c,row);
        }catch(_){local(()=>error='Enter valid merchant, INR amount and date.');}
      },child:const Text('Save review'))])));
  merchant.dispose();amount.dispose();date.dispose();return result;
}
class ReviewScreen extends StatefulWidget{
  final ImportBatch batch;
  final List<Transaction> existing;
  const ReviewScreen({super.key,required this.batch,required this.existing});
  @override State<ReviewScreen> createState()=>_ReviewState();
}
class _ReviewState extends State<ReviewScreen>{
  late final List<Transaction> rows=widget.batch.rows.toList();
  late final Set<String> known=widget.existing.map((r)=>r.id).toSet();
  late final Set<String> checked={for(final r in rows)
    if(!known.contains(r.id)&&!possible(r))r.id};
  bool possible(Transaction row)=>widget.existing.any(row.possibleDuplicate) ||
    rows.any((other)=>row.possibleDuplicate(other));
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Review import')),
    bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:FilledButton(
      onPressed:checked.isEmpty?null:()=>Navigator.pop(context,rows.where((r)=>checked.contains(r.id)&&!known.contains(r.id)).toList()),
      child:Text('Save ${checked.length} selected records')))),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Text('${rows.length} extracted records',style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
      const Text('Confirm dates, merchants, amounts and directions. Possible duplicates are not automatically merged. Tap a record to edit.'),
      if(widget.batch.warnings.isNotEmpty)panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${widget.batch.warnings.length} parsing notes',style:const TextStyle(fontWeight:FontWeight.bold)),
        ...widget.batch.warnings.take(12).map((note)=>Text(note)),
        if(widget.batch.warnings.length>12)const Text('Additional skipped records are not shown.'),
      ])),
      ...rows.asMap().entries.map((e){
        final row=e.value,duplicate=known.contains(row.id),uncertain=possible(row);
        return Card(child:Row(children:[
          Checkbox(value:checked.contains(row.id),onChanged:duplicate?null:(v)=>setState(()=>v==true?checked.add(row.id):checked.remove(row.id))),
          Expanded(child:ListTile(title:Text(row.merchant),subtitle:Text('${dateKey(row.date)} · ${row.category}\n${duplicate?"Already imported":uncertain?"Potential duplicate — verify":"Ready for review"}'),
            trailing:Text('${row.direction==Direction.debit?"−":"+"}${money(row.paise)}',style:const TextStyle(fontWeight:FontWeight.bold)),
            onTap:duplicate?null:()async{
              final updated=await editRecord(context,row,row.account);
              if(updated!=null&&mounted)setState((){rows[e.key]=updated;if(possible(updated))checked.remove(updated.id);});
            })),
        ]));
      }),
      if(rows.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('No supported records extracted. Try CSV or manual entry.')),
    ]),
  );
}
