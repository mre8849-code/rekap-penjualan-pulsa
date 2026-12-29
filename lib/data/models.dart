class AccountBalance {
  final String id;
  final String name;
  final String kind;
  final int openingBalance;
  final int currentBalance;
  final int sortOrder;

  const AccountBalance({
    required this.id,
    required this.name,
    required this.kind,
    required this.openingBalance,
    required this.currentBalance,
    required this.sortOrder,
  });

  int get netChange => currentBalance - openingBalance;
}

class TxItem {
  final int? id;
  final String txDate;
  final String title;
  final String accountId;
  final String txType;
  final int modalOut;
  final int sellIn;
  final int profit;
  final int accountDelta;
  final int cashDelta;
  final String weekKey;

  const TxItem({
    this.id,
    required this.txDate,
    required this.title,
    required this.accountId,
    required this.txType,
    required this.modalOut,
    required this.sellIn,
    required this.profit,
    required this.accountDelta,
    required this.cashDelta,
    required this.weekKey,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'tx_date': txDate,
        'title': title,
        'account_id': accountId,
        'tx_type': txType,
        'modal_out': modalOut,
        'sell_in': sellIn,
        'profit': profit,
        'account_delta': accountDelta,
        'cash_delta': cashDelta,
        'week_key': weekKey,
      };
}

class CashflowSummary {
  final List<AccountBalance> accounts;
  final int totalOpening;
  final int totalCurrent;
  final int totalProfit;
  final int reconciliationDiff;
  final int cashDrawerBalance;

  const CashflowSummary({
    required this.accounts,
    required this.totalOpening,
    required this.totalCurrent,
    required this.totalProfit,
    required this.reconciliationDiff,
    required this.cashDrawerBalance,
  });

  bool get isBalanced => reconciliationDiff == 0;
}
