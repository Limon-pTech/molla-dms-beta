import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import '../utils/snackbar_helper.dart';

class ThermalPrintHelper {
  static Future<List<BluetoothInfo>> getBondedPrinters() async {
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<bool> isConnected() async {
    return await PrintBluetoothThermal.connectionStatus;
  }

  static Future<bool> connect(String macAddress) async {
    return await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
  }

  static Future<bool> printRetailInvoice({
    required String businessLabel,
    required String xcounternum,
    required String xcus,
    required String xdate,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
  }) async {
    final connected = await isConnected();
    if (!connected) return false;

    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    List<int> bytes = [];

    // Header
    bytes += generator.text(
      'pTech - DMS',
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );
    bytes += generator.text(
      '$businessLabel Retail Invoice',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.hr();

    // Order info
    bytes += generator.text('Order : $xcounternum');
    bytes += generator.text('Date  : $xdate');
    bytes += generator.text('Cust  : $xcus');
    bytes += generator.hr();

    // Items header
    bytes += generator.row([
      PosColumn(text: 'Item', width: 14, styles: const PosStyles(bold: true)),
      PosColumn(text: 'Qty', width: 4, styles: const PosStyles(bold: true, align: PosAlign.right)),
      PosColumn(text: 'Rate', width: 6, styles: const PosStyles(bold: true, align: PosAlign.right)),
      PosColumn(text: 'Amt', width: 8, styles: const PosStyles(bold: true, align: PosAlign.right)),
    ]);
    bytes += generator.hr();

    // Items
    for (final item in items) {
      final desc = (item['xdesc']?.toString() ?? item['xitem']?.toString() ?? '-').substring(0, 14);
      final qty = (item['xqty'] is num ? item['xqty'] : double.tryParse(item['xqty'].toString()))?.toDouble() ?? 0.0;
      final rate = (item['xrate'] is num ? item['xrate'] : double.tryParse(item['xrate'].toString()))?.toDouble() ?? 0.0;
      final amt = qty * rate;
      bytes += generator.row([
        PosColumn(text: desc, width: 14),
        PosColumn(text: qty.toStringAsFixed(0), width: 4, styles: const PosStyles(align: PosAlign.right)),
        PosColumn(text: rate.toStringAsFixed(2), width: 6, styles: const PosStyles(align: PosAlign.right)),
        PosColumn(text: amt.toStringAsFixed(2), width: 8, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }

    bytes += generator.hr();
    bytes += generator.row([
      PosColumn(text: 'TOTAL', width: 24, styles: const PosStyles(bold: true)),
      PosColumn(
        text: totalAmount.toStringAsFixed(2),
        width: 8,
        styles: const PosStyles(bold: true, align: PosAlign.right),
      ),
    ]);
    bytes += generator.hr();

    // Footer
    bytes += generator.feed(1);
    bytes += generator.text(
      'Thank you!',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.feed(2);
    bytes += generator.cut();

    return await PrintBluetoothThermal.writeBytes(Uint8List.fromList(bytes));
  }

  static Widget buildReceiptPreview({
    required String businessLabel,
    required String xcounternum,
    required String xcus,
    required String xdate,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
  }) {
    final receiptLines = <Widget>[];

    receiptLines.add(
      const Center(
        child: Text(
          'pTech - DMS',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
    );
    receiptLines.add(
      Center(
        child: Text(
          '$businessLabel Retail Invoice',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ),
    );
    receiptLines.add(const Divider(height: 16));

    receiptLines.add(Text('Order : $xcounternum', style: const TextStyle(fontSize: 12)));
    receiptLines.add(Text('Date  : $xdate', style: const TextStyle(fontSize: 12)));
    receiptLines.add(Text('Cust  : $xcus', style: const TextStyle(fontSize: 12)));
    receiptLines.add(const Divider(height: 16));

    receiptLines.add(
      Row(
        children: const [
          Expanded(flex: 3, child: Text('Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
          Expanded(flex: 1, child: Text('Qty', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
          Expanded(flex: 2, child: Text('Rate', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
          Expanded(flex: 2, child: Text('Amt', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
        ],
      ),
    );
    receiptLines.add(const Divider(height: 12));

    for (final item in items) {
      final desc = (item['xdesc']?.toString() ?? item['xitem']?.toString() ?? '-');
      final qty = (item['xqty'] is num ? item['xqty'] : double.tryParse(item['xqty'].toString()))?.toDouble() ?? 0.0;
      final rate = (item['xrate'] is num ? item['xrate'] : double.tryParse(item['xrate'].toString()))?.toDouble() ?? 0.0;
      final amt = qty * rate;
      receiptLines.add(
        Row(
          children: [
            Expanded(flex: 3, child: Text(desc, style: const TextStyle(fontSize: 11))),
            Expanded(flex: 1, child: Text(qty.toStringAsFixed(0), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
            Expanded(flex: 2, child: Text(rate.toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
            Expanded(flex: 2, child: Text(amt.toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
          ],
        ),
      );
    }

    receiptLines.add(const Divider(height: 12));
    receiptLines.add(
      Row(
        children: [
          const Expanded(
            flex: 6,
            child: Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          Expanded(
            flex: 2,
            child: Text(totalAmount.toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
        ],
      ),
    );
    receiptLines.add(const Divider(height: 16));
    receiptLines.add(
      const Center(
        child: Text('Thank you!', style: TextStyle(fontSize: 12)),
      ),
    );

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: receiptLines,
      ),
    );
  }

  static Future<void> showPrintPreviewDialog({
    required BuildContext context,
    required String businessLabel,
    required String xcounternum,
    required String xcus,
    required String xdate,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
  }) async {
    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F2937),
          title: const Text('Print Preview', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: buildReceiptPreview(
              businessLabel: businessLabel,
              xcounternum: xcounternum,
              xcus: xcus,
              xdate: xdate,
              items: items,
              totalAmount: totalAmount,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await showPrinterDialog(
                  context: context,
                  businessLabel: businessLabel,
                  xcounternum: xcounternum,
                  xcus: xcus,
                  xdate: xdate,
                  items: items,
                  totalAmount: totalAmount,
                );
              },
              icon: const Icon(Icons.print, size: 16),
              label: const Text('Print'),
            ),
          ],
        );
      },
    );
  }

  static Future<void> showPrinterDialog({
    required BuildContext context,
    required String businessLabel,
    required String xcounternum,
    required String xcus,
    required String xdate,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
  }) async {
    bool? connected = await isConnected();
    if (connected == true) {
      final ok = await printRetailInvoice(
        businessLabel: businessLabel,
        xcounternum: xcounternum,
        xcus: xcus,
        xdate: xdate,
        items: items,
        totalAmount: totalAmount,
      );
      if (context.mounted) {
        ok ? SnackBarHelper.showSuccess('Printed successfully') : SnackBarHelper.showError('Print failed');
      }
      return;
    }

    if (!context.mounted) return;

    final printers = await getBondedPrinters();
    if (!context.mounted) return;

    if (printers.isEmpty) {
      SnackBarHelper.showInfo('No paired Bluetooth printers found');
      return;
    }

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Select Printer'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: printers.length,
              itemBuilder: (context, index) {
                final p = printers[index];
                return ListTile(
                  leading: const Icon(Icons.print),
                  title: Text(p.name.isNotEmpty ? p.name : 'Unknown'),
                  subtitle: Text(p.macAdress),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final ok = await connect(p.macAdress);
                    if (!context.mounted) return;
                     if (!ok) {
                       SnackBarHelper.showError('Failed to connect to printer');
                       return;
                     }
                    final printed = await printRetailInvoice(
                      businessLabel: businessLabel,
                      xcounternum: xcounternum,
                      xcus: xcus,
                      xdate: xdate,
                      items: items,
                      totalAmount: totalAmount,
                    );
                    if (context.mounted) {
                      printed ? SnackBarHelper.showSuccess('Printed successfully') : SnackBarHelper.showError('Print failed');
                    }
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}
