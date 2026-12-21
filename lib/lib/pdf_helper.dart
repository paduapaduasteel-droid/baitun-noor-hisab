import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'db_helper.dart';

class PdfReportHelper {
  static Future<void> generateAndPrintReport({
    required String title,
    required MosqueSettings settings,
    required BalanceSummary balanceSummary,
    required List<TransactionModel> transactions,
  }) async {
    final incomes = transactions.where((t) => t.type == 'income').toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final expenses = transactions.where((t) => t.type == 'expense').toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final transfers = transactions.where((t) => t.type == 'transfer').toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    double totalInc = incomes.fold(0, (sum, item) => sum + item.amount);
    double totalExp = expenses.fold(0, (sum, item) => sum + item.amount);

    final maxRows =
        incomes.length > expenses.length ? incomes.length : expenses.length;

    final rowsHtml = StringBuffer();
    for (int i = 0; i < maxRows; i++) {
      final inc = i < incomes.length ? incomes[i] : null;
      final exp = i < expenses.length ? expenses[i] : null;

      rowsHtml.write('''
        <tr>
          <td>${inc != null ? formatDateBn(inc.date) : ''}</td>
          <td>${inc != null ? '${inc.categoryTitle}${inc.note.isNotEmpty ? ' (${inc.note})' : ''}' : ''}</td>
          <td class="num">${inc != null ? formatBDT(inc.amount) : ''}</td>
          <td class="divider">${exp != null ? formatDateBn(exp.date) : ''}</td>
          <td>${exp != null ? '${exp.categoryTitle}${exp.note.isNotEmpty ? ' (${exp.note})' : ''}' : ''}</td>
          <td class="num">${exp != null ? formatBDT(exp.amount) : ''}</td>
        </tr>
      ''');
    }

    final transferHtml = StringBuffer();
    if (transfers.isNotEmpty) {
      transferHtml.write(
          '<h3>ব্যাংক ও ক্যাশ আদান-প্রদান (আয়-ব্যয়ের বাইরে)</h3><ul>');
      for (final tr in transfers) {
        final label = tr.transferType == 'bank_to_cash'
            ? 'ব্যাংক থেকে উত্তোলন (ক্যাশে জমা)'
            : 'ব্যাংকে জমা (ক্যাশ থেকে)';
        transferHtml.write(
            '<li>${formatDateBn(tr.date)} — $label: <b>${formatBDT(tr.amount)}</b> ${tr.note.isNotEmpty ? '(${tr.note})' : ''}</li>');
      }
      transferHtml.write('</ul>');
    }

    final html = '''
    <!DOCTYPE html>
    <html lang="bn">
    <head>
      <meta charset="UTF-8">
      <style>
        body { font-family: sans-serif; padding: 16px; color: #111827; font-size: 12px; }
        .header { text-align: center; margin-bottom: 14px; border-bottom: 2px solid #065F46; padding-bottom: 8px; }
        .header h1 { margin: 0; color: #065F46; font-size: 20px; }
        .header p { margin: 4px 0 0; font-size: 13px; font-weight: bold; color: #374151; }
        .summary-grid { display: flex; justify-content: space-between; margin-bottom: 14px; gap: 8px; }
        .box { flex: 1; border: 1px solid #D1D5DB; border-radius: 6px; padding: 8px; text-align: center; background: #F9FAFB; }
        .box span { display: block; font-size: 11px; color: #6B7280; }
        .box strong { font-size: 14px; color: #065F46; }
        table { width: 100%; border-collapse: collapse; margin-top: 8px; }
        th, td { border: 1px solid #9CA3AF; padding: 5px 6px; text-align: left; }
        th { background-color: #065F46; color: white; text-align: center; }
        .sub-th { background-color: #ECFDF5; color: #065F46; font-weight: bold; text-align: center; }
        .num { text-align: right; font-weight: bold; white-space: nowrap; }
        .divider { border-left: 2.5px solid #065F46; }
        .total-row { background-color: #FEF3C7; font-weight: bold; }
        .footer { margin-top: 28px; display: flex; justify-content: space-between; font-size: 12px; }
        .sign { border-top: 1px solid #374151; padding-top: 4px; width: 140px; text-align: center; }
      </style>
    </head>
    <body>
      <div class="header">
        <h1>${settings.mosqueName}</h1>
        <p>$title</p>
      </div>

      <div class="summary-grid">
        <div class="box"><span>এই সময়ের মোট আয়</span><strong>${formatBDT(totalInc)}</strong></div>
        <div class="box"><span>এই সময়ের মোট ব্যয়</span><strong style="color:#B91C1C">${formatBDT(totalExp)}</strong></div>
        <div class="box"><span>বর্তমান হাতে নগদ</span><strong>${formatBDT(balanceSummary.cashInHand)}</strong></div>
        <div class="box"><span>বর্তমান ব্যাংক স্থিতি</span><strong>${formatBDT(balanceSummary.bankBalance)}</strong></div>
        <div class="box"><span>মোট তহবিল</span><strong>${formatBDT(balanceSummary.totalBalance)}</strong></div>
      </div>

      <table>
        <thead>
          <tr>
            <th colspan="3">আয়ের হিসাব</th>
            <th colspan="3" class="divider">ব্যয়ের হিসাব</th>
          </tr>
          <tr>
            <td class="sub-th">তারিখ</td>
            <td class="sub-th">খাত ও বিবরণ</td>
            <td class="sub-th">পরিমাণ</td>
            <td class="sub-th divider">তারিখ</td>
            <td class="sub-th">খাত ও বিবরণ</td>
            <td class="sub-th">পরিমাণ</td>
          </tr>
        </thead>
        <tbody>
          ${rowsHtml.toString()}
          <tr class="total-row">
            <td colspan="2" style="text-align:right">মোট আয় =</td>
            <td class="num">${formatBDT(totalInc)}</td>
            <td colspan="2" class="divider" style="text-align:right">মোট ব্যয় =</td>
            <td class="num">${formatBDT(totalExp)}</td>
          </tr>
        </tbody>
      </table>

      ${transferHtml.toString()}

      <div class="footer">
        <div class="sign">ক্যাশিয়ার / হিসাবরক্ষক</div>
        <div class="sign">সাধারণ সম্পাদক</div>
        <div class="sign">সভাপতি</div>
      </div>
    </body>
    </html>
    ''';

    await Printing.layoutPdf(
      name: '${settings.mosqueName}_$title.pdf',
      onLayout: (PdfPageFormat format) async =>
          await Printing.convertHtml(format: format, html: html),
    );
  }
}
