import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/transaction.dart';
import '../data/ledger.dart';
import '../data/demo.dart';

class LedgerState {
  final List<Transaction> rows;
  final Map<String,int> budgets;
  final bool demo;
  const LedgerState(this.rows,this.budgets,{this.demo=false});
  List<Transaction> get visible => rows.where((r)=>demo ? r.source=='demo':r.source!='demo').toList();
}
class LedgerCubit extends Cubit<LedgerState> {
  final Ledger ledger;
  LedgerCubit(this.ledger):super(const LedgerState([],{}));
  Future<void> refresh() async => emit(LedgerState(await ledger.all(),await ledger.budgets(),demo:state.demo));
  Future<void> add(List<Transaction> rows) async {await ledger.add(rows);await refresh();}
  Future<void> toggleDemo(bool enabled) async {
    if(enabled) await ledger.add(demoRows(DateTime.now()));
    emit(LedgerState(await ledger.all(),await ledger.budgets(),demo:enabled));
  }
  Future<void> category(Transaction row,String c) async {await ledger.recategorize(row,c);await refresh();}
  Future<void> remove(Transaction row) async {await ledger.remove(row.id);await refresh();}
  Future<void> budget(String c,int p) async {await ledger.budget(c,p);await refresh();}
  Future<void> clear() async {await ledger.clear();emit(const LedgerState([],{}));}
}
