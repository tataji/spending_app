// import 'package:flutter_test/flutter_test.dart';
// import 'package:spendmind_ai/domain/transaction.dart';
// import 'package:spendmind_ai/domain/analytics.dart';
// import 'package:spendmind_ai/data/parsers.dart';
// import 'package:spendmind_ai/data/demo.dart';
// import 'package:spendmind_ai/ai/assistant.dart';
// import 'package:spendmind_ai/ai/categorization_agent.dart';
// import 'package:spendmind_ai/ai/gemma.dart';

// class FakeModel implements IntentModel{
//   final String response;
//   @override final bool ready;
//   FakeModel(this.response,{this.ready=true});
//   @override Future<String> generate(String prompt)async=>response;
// }
// void main(){
//   test('integer paise and INR syntax',(){
//     expect(parsePaise('₹1,250.05'),125005);
//     expect(()=>parsePaise('1.001'),throwsFormatException);
//     expect(()=>parsePaise('USD 5'),throwsFormatException);
//     expect(()=>parseBankDate('31/02/2025'),throwsFormatException);
//   });
//   test('CSV import preserves separate same-day identical transactions and repeated import ids',(){
//     const input='Date,Description,Debit,Credit,Reference\n2026-12-01,Swiggy,120.50,,a\n2026-12-01,Swiggy,120.50,,a\n2026-12-02,Salary,,50000,b\n2026-12-03,Ambiguous,10,20,c';
//     final batch=parseCsv(input,'A');
//     expect(batch.rows.length,3);expect(batch.warnings.length,1);
//     expect(batch.rows[0].id,isNot(batch.rows[1].id));
//     expect(batch.rows[0].id,parseCsv(input,'A').rows.first.id);
//     expect(batch.rows.first.category,'Food & dining');
//     expect(batch.rows.first.paise,12050);
//   });
//   test('statement rejects implicit balance and invalid direction',(){
//     final b=parseStatementText('2026-12-01 Swiggy 200.50 DR\n2026-12-02 Salary 50000 CR\n2026-12-03 Unknown 100 9000', 'A');
//     expect(b.rows.length,2);expect(b.warnings.length,1);
//   });
//   test('email skips OTP, failed and ambiguous amounts',(){
//     Transaction? parse(String body)=>parseFinancialEmail(body:body,subject:'Transaction',id:'a',received:DateTime(2026,12,2),account:'A');
//     expect(parse('INR 300 paid at Swiggy on 02 Dec')?.paise,30000);
//     expect(parse('OTP 123456 paid INR 300'),isNull);
//     expect(parse('INR 300 payment failed'),isNull);
//     expect(parse('INR 300 debited. Balance INR 9000'),isNull);
//   });
//   test('account totals exclude transfers and investments, treat refund separately',(){
//     Transaction row(int p,Direction d,String c)=>Transaction.create(merchant:c,date:DateTime(2026,12,1),paise:p,direction:d,source:'manual',account:'A',identity:c,category:c);
//     final spending=Spending([row(100000,Direction.credit,'Income'),row(30000,Direction.debit,'Food & dining'),
//       row(5000,Direction.credit,'Refund'),row(20000,Direction.debit,'Transfer'),row(10000,Direction.debit,'Investments')]);
//     final period=Period.month(DateTime(2026,12,14));
//     expect(spending.expense(period),30000);expect(spending.income(period),100000);expect(spending.net(period),75000);
//   });
//   test('tool validator rejects write and arbitrary SQL',(){
//     expect(()=>ToolCall.parse('{"tool":"delete","period":"this_month"}'),throwsFormatException);
//     expect(()=>ToolCall.parse('{"tool":"summary","period":"this_month","sql":"DROP TABLE"}'),throwsFormatException);
//     expect(()=>ToolCall.parse('{"tool":"category","period":"this_month","filter":"bad"}'),throwsFormatException);
//   });
//   test('AI routes query and deterministic value is grounded',()async{
//     final model=FakeModel('{"tool":"category","period":"this_month","filter":"Food & dining"}');
//     final rows=parseCsv('Date,Description,Debit,Credit\n2026-12-01,Swiggy,125.50,','A').rows;
//     final response=await FinanceAssistant(model).ask('food spend',rows,{},DateTime(2026,12,3));
//     expect(response.answer,contains('125.50'));expect(response.trace,contains('Gemma'));
//   });
//   test('invalid model output falls back safely',()async{
//     final response=await FinanceAssistant(FakeModel('not json')).ask('Compare expenses with last month',[],{},DateTime(2026,12,3));
//     expect(response.trace,contains('local rules'));expect(response.answer,contains('No previous spending baseline'));
//   });
//   test('Gemma category suggestion is advisory and validated',()async{
//     final row=parseCsv('Date,Description,Debit,Credit\n2026-12-01,Demo merchant,125.50,','A').rows.first;
//     expect(await CategorizationAgent(FakeModel('{"category":"Shopping"}')).suggest(row),'Shopping');
//     expect(row.category,'Other');
//     expect(await CategorizationAgent(FakeModel('{"category":"Income"}')).suggest(row),'Other');
//   });
//   test('recurring candidates require three months',(){
//     final s=Spending(demoRows(DateTime(2026,12,19)));
//     expect(s.recurring().keys,contains('Netflix subscription'));
//     expect(s.forecast(DateTime(2026,12,19)),isNotNull);
//   });
// }
