int? parseCents(String input, {int maxCents = 2147483647}) {
  final match = RegExp(r'^(\d+)(?:[,.](\d{1,2}))?$').firstMatch(input.trim());
  if (match == null) return null;
  final euros = int.tryParse(match[1]!);
  if (euros == null || euros > maxCents ~/ 100) return null;
  final cents = euros * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return cents <= maxCents ? cents : null;
}

List<int> equalShares(int total, int count) {
  if (total <= 0 || count <= 0) {
    throw ArgumentError('Importe o participantes inválidos.');
  }
  return List.generate(
    count,
    (index) => total ~/ count + (index < total % count ? 1 : 0),
  );
}

bool validShares(int total, Iterable<int> shares) =>
    total > 0 &&
    shares.isNotEmpty &&
    shares.every((value) => value >= 0) &&
    shares.fold(0, (sum, value) => sum + value) == total;

typedef Share = ({String user, int cents});
typedef ExpenseAmount = ({String payer, int cents, List<Share> shares});

class Balance {
  int paid = 0;
  int assigned = 0;
  int get net => paid - assigned;
}

Map<String, Balance> balances(
  Iterable<String> members,
  Iterable<ExpenseAmount> expenses,
) {
  final result = {for (final member in members) member: Balance()};
  for (final expense in expenses) {
    result[expense.payer]!.paid += expense.cents;
    for (final share in expense.shares) {
      result[share.user]!.assigned += share.cents;
    }
  }
  return result;
}
