import 'package:flutter/material.dart';
import '../domain/transaction.dart';

const mint=Color(0xff087f69);
const navy=Color(0xff0d2d30);
const chartColors=[Color(0xff0d8875),Color(0xffe8ae4a),Color(0xff8b9ee7),Color(0xffe88176),Color(0xff86ba8a),Color(0xffa2a5b4)];
Widget section(String title,{Widget? action})=>Padding(padding:const EdgeInsets.only(top:20,bottom:10),
  child:Row(children:[Expanded(child:Text(title,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w700))),if(action!=null)action]));
Widget panel(BuildContext context,Widget child)=>Container(
  padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,
    borderRadius:BorderRadius.circular(20),border:Border.all(color:Theme.of(context).dividerColor.withValues(alpha:.35))),child:child);
Widget muted(BuildContext c,String text)=>Text(text,style:TextStyle(color:Theme.of(c).colorScheme.onSurfaceVariant,fontSize:13));
IconData categoryIcon(String c)=>switch(c){
  'Food & dining'=>Icons.restaurant_rounded,'Groceries'=>Icons.local_grocery_store_outlined,
  'Shopping'=>Icons.shopping_bag_outlined,'Housing'=>Icons.home_outlined,'Transport'=>Icons.directions_car_outlined,
  'Subscriptions'=>Icons.subscriptions_outlined,'Income'=>Icons.south_west_rounded,'Health'=>Icons.medical_services_outlined,
  'Utilities'=>Icons.bolt_rounded,'Loans'=>Icons.account_balance_outlined,'Travel'=>Icons.flight_outlined,
  _=>Icons.receipt_long_outlined,
};
class TransactionTile extends StatelessWidget {
  final Transaction row;
  final VoidCallback? onTap;
  const TransactionTile(this.row,{super.key,this.onTap});
  @override Widget build(BuildContext context)=>ListTile(
    contentPadding:const EdgeInsets.symmetric(horizontal:4,vertical:3),
    leading:CircleAvatar(backgroundColor:Theme.of(context).colorScheme.primaryContainer,
      foregroundColor:Theme.of(context).colorScheme.onPrimaryContainer,child:Icon(categoryIcon(row.category))),
    title:Text(row.merchant,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),
    subtitle:Text('${row.category} · ${dateKey(row.date)} · ${row.source}'),
    trailing:Text('${row.direction==Direction.credit?"+":"−"}${money(row.paise)}',
      style:TextStyle(fontWeight:FontWeight.w700,color:row.direction==Direction.credit?mint:null)),
    onTap:onTap,
  );
}
void notify(BuildContext context,String message)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
Future<bool> confirm(BuildContext context,String title,String text) async => await showDialog<bool>(
  context:context,builder:(c)=>AlertDialog(title:Text(title),content:Text(text),actions:[
    TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Continue')),
  ]))??false;
Future<String?> askText(BuildContext context,String title,String hint,{bool secret=false,String initial=''}) async {
  final controller=TextEditingController(text:initial);
  final result=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:Text(title),
    content:TextField(controller:controller,obscureText:secret,autocorrect:!secret,
      decoration:InputDecoration(hintText:hint),autofocus:true),
    actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(c,controller.text.trim()),child:const Text('Continue'))]));
  controller.dispose();return result;
}
