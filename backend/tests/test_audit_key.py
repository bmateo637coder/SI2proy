import base64
import hashlib
import pytest
from cryptography.fernet import Fernet
from audit_key import canonical_key, load_key


def test_base64_normalization_preserves_existing_encrypted_history():
    raw=b'\xfb'*32
    standard=base64.b64encode(raw).decode();canonical=base64.urlsafe_b64encode(raw).decode()
    # Las versiones recientes exigen el alfabeto URL-safe. Ambos textos
    # representan exactamente los mismos 32 bytes de cifrado.
    token=Fernet(canonical.encode()).encrypt(b'historial existente')
    assert base64.b64decode(standard)==base64.urlsafe_b64decode(canonical)
    assert canonical_key(standard)==canonical
    assert Fernet(canonical_key(standard).encode()).decrypt(token)==b'historial existente'
    assert canonical_key('  '+canonical+'\n')==canonical


def test_only_expected_key_is_accepted_and_nothing_is_generated():
    raw=b'\xfb'*32;standard=base64.b64encode(raw).decode();canonical=canonical_key(standard)
    digest=hashlib.sha256(canonical.encode()).hexdigest()
    assert load_key(standard.replace('+',' '),digest)==canonical
    with pytest.raises(ValueError):load_key(standard.replace('+',' '))
    with pytest.raises(ValueError):load_key(Fernet.generate_key().decode(),digest)
    for value in ('test-fernet','','a'*44,None):
        with pytest.raises(ValueError):canonical_key(value)
