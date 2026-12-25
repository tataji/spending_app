import '../domain/transaction.dart';
List<Transaction> demoRows(DateTime now) {
  final rows=<Transaction>[];
  final month=DateTime(now.year,now.month);
  for(var offset=-5;offset<=0;offset++){
    final start=DateTime(month.year,month.month+offset);
    void add(int day,String merchant,int p,Direction direction,[String? c]){
      final date=DateTime(start.year,start.month,day);
      if(date.isAfter(now)) return;
      rows.add(Transaction.create(merchant:merchant,date:date,paise:p*100,direction:direction,
        source:'demo',account:'Demo account',identity:'$offset|$day|$merchant',category:c));
    }
    add(1,'Salary credit',92000,Direction.credit);
    add(2,'Rent',22000,Direction.debit);
    add(3,'Netflix subscription',649,Direction.debit);
    add(5,'Spotify subscription',119,Direction.debit);
    add(7,'Home loan EMI',9500,Direction.debit);
    for(var i=2;i<=27;i+=3){
      add(i,'Swiggy',420+i*15+(offset+5)*25,Direction.debit);
      add(i,'Uber',150+i*5,Direction.debit);
    }
    for(var i=4;i<=25;i+=7) {
      add(i,'BigBasket groceries',1600+i*25,Direction.debit);
    }
    add(10,'Electricity',1650,Direction.debit);
    add(14,'Amazon shopping',2600+(offset+5)*350,Direction.debit);
    add(20,'Pharmacy',850,Direction.debit);
  }
  return rows;
}
