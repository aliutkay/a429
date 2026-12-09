"""AXIL Studio hat kilitleri (link / exclusive / guard) için ortak yardımcılar.

AXIL Studio (scoped_lock özelliği olan sürümler) üç tür kilit verir:
    link       kapsamsız lock(): hattın tamamı bu arayüzde; başka hiçbir blok karta erişemez.
               Hat yakalama gibi en yüksek veri akışı gereken işler için.
    exclusive  lock(scope=...): yalnızca kapsamdaki registerlar kilitli; kartın geri kalanı
               Debug Bridge'e ve diğer arayüzlere açık (ör. FREEZE'li RX okuma, PCS yükleme).
    guard      lock(scope=..., mode="guard"): kimse engellenmez; kapsama başkası yazarsa iki taraf
               da uyarılır (otonom test sürerken).

Eski Studio / eski axil_client / simülatör: kapsamlı istek tüm hattı kilitler, guard atlanır.
"""

from __future__ import annotations

import contextlib

PCS_WINDOW = 0x10000          # cmd_seq'in kendi register penceresi (I-mem/D-mem portları dahil)


class Held:
    """Alınan kilit: release() ile bırakılır (iki kez çağrılabilir)."""

    def __init__(self, client, lock_id=None, held=False, scoped=False, nested=False):
        self.client = client
        self.id = lock_id
        self.held = held
        self.scoped = scoped        # Studio kapsamlı kilidi verdi (False: tüm hat ya da hiç)
        self.nested = nested        # kimliksiz kilit içinde kimliksiz kilit: dıştaki bırakır

    def release(self):
        if not self.held:
            return
        self.held = False
        if self.id is None:
            _depth(self.client, -1)
            if self.nested:
                return
        unlock = getattr(self.client, "unlock", None)
        if unlock is None:
            return
        try:
            if self.id is not None:
                unlock(self.id)
            else:
                unlock()
        except TypeError:
            unlock()
        except Exception:  # noqa: BLE001  (bağlantı kopmuşsa kilit zaten kalktı)
            pass


def _depth(client, step: int) -> int:
    """Kimliksiz (eski Studio / simülatör) kilitlerin iç içe sayısı: unlock() hepsini bıraktığı için
    içteki kilit dıştakini erken kaldırmasın."""
    d = max(0, getattr(client, "_a429_lock_depth", 0) + step)
    try:
        client._a429_lock_depth = d
    except AttributeError:
        pass
    return d


def supports_scope(client) -> bool:
    return "scoped_lock" in (getattr(client, "features", None) or [])


def acquire(client, scope=None, mode: str = "exclusive", label: str = "", wait: int | None = None) -> Held:
    """scope None: tüm hat (link). scope: IP adı, {"addr", "size"} ya da bunların listesi."""
    lock = getattr(client, "lock", None)
    if lock is None:
        return Held(client)
    if scope is not None and supports_scope(client):
        try:
            lid = lock(scope=scope, mode=mode, label=label or None, wait=wait)
            return Held(client, lid, True, True)
        except TypeError:
            pass
    if scope is not None and mode == "guard":
        return Held(client)         # eski Studio: guard yok, kimse engellenmez
    if not supports_scope(client) and getattr(client, "_a429_lock_depth", 0) > 0:
        _depth(client, +1)
        return Held(client, None, True, False, nested=True)
    try:
        lid = lock(label=label or None, wait=wait) if supports_scope(client) else lock()
    except TypeError:
        lid = lock()
    lid = lid if isinstance(lid, int) else None
    if lid is None:
        _depth(client, +1)
    return Held(client, lid, True, False)


@contextlib.contextmanager
def held(client, scope=None, mode: str = "exclusive", label: str = "", wait: int | None = None):
    h = acquire(client, scope, mode, label, wait)
    try:
        yield h
    finally:
        h.release()


def ip_scope(client):
    """Bu arayüzün ARINC 429 IP'si: adres haritasındaki adı (yoksa None)."""
    ip = getattr(client, "ip", None)
    return ip.get("name") if isinstance(ip, dict) and ip.get("name") else None


def pcs_scope(pcs_base: int, name: str = ""):
    """PCS (cmd_seq): adres haritasındaki adı ya da kendi penceresi."""
    return name or {"addr": int(pcs_base) & 0xFFFFFFFF, "size": PCS_WINDOW}
