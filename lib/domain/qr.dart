/// The most bytes a QR code holds: past this the code gets too dense to
/// read from a phone screen.
const qrMaxBytes = 1200;

/// Whether [bytes] (UTF-8 text or binary) fit in a QR code readable from a
/// screen.
bool fitsInQr(List<int> bytes) => bytes.length <= qrMaxBytes;
