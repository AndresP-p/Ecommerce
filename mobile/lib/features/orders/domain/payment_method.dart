enum PaymentMethod {
  bankTransfer(
    id: 'bank_transfer',
    title: 'Transferencia Bancaria',
    subtitle: 'Banco Pichincha, Guayaquil o Produbanco',
  ),
  creditCard(
    id: 'credit_card',
    title: 'Tarjeta de Crédito / Débito',
    subtitle: 'Visa, Mastercard, Diners (Pasarela segura)',
  ),
  cashOnDelivery(
    id: 'cash_on_delivery',
    title: 'Pago Contra Entrega',
    subtitle: 'Efectivo al recibir en tu domicilio',
  );

  const PaymentMethod({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}
