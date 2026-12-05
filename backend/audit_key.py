"""Normaliza representaciones Base64 de la misma clave, sin generar otra."""
import base64
import hashlib


def canonical_key(raw):
    try:
        value = raw.decode('ascii') if isinstance(raw, bytes) else raw
        if not isinstance(value, str): raise ValueError()
        decoded = base64.b64decode(value.strip().encode('ascii'), altchars=b'-_', validate=True)
        if len(decoded) != 32: raise ValueError()
        return base64.urlsafe_b64encode(decoded).decode('ascii')
    except (ValueError, TypeError, UnicodeError):
        raise ValueError('La clave de auditoría debe representar exactamente 32 bytes en Base64.') from None


def load_key(raw, expected_hash=''):
    # Algunos formularios convierten el signo + del Base64 estándar en espacio.
    # Solo se acepta esa reparación cuando coincide con la huella esperada.
    candidates = [raw]
    if expected_hash and isinstance(raw, str) and ' ' in raw: candidates.append(raw.replace(' ', '+').strip('\r\n\t'))
    for candidate in candidates:
        try:
            key = canonical_key(candidate)
            if expected_hash and hashlib.sha256(key.encode()).hexdigest() != expected_hash: continue
            return key
        except ValueError: pass
    raise ValueError('La clave entregada al proceso no coincide con la configuración verificada.')
