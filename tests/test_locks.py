"""a429.locks: AXIL Studio kilit yardımcıları — yeni Studio (kapsamlı kilit), eski Studio ve simülatör."""

from a429 import locks as LK


class NewStudio:
    """scoped_lock özelliği olan AxilClient gibi davranır."""
    features = ["scoped_lock", "guard", "wait"]
    ip = {"name": "A429_0"}

    def __init__(self):
        self.calls = []
        self.n = 0

    def lock(self, scope=None, mode=None, wait=None, label=None):
        self.n += 1
        self.calls.append(("lock", scope, mode, label))
        return self.n

    def unlock(self, lock=None):
        self.calls.append(("unlock", lock))


class OldStudio:
    """Eski AxilClient: lock() / unlock() argümansız, tüm hat."""

    def __init__(self):
        self.calls = []

    def lock(self):
        self.calls.append("lock")

    def unlock(self):
        self.calls.append("unlock")


def test_new_studio_scoped_and_guard():
    c = NewStudio()
    with LK.held(c, LK.ip_scope(c), label="RX okuma") as h:
        assert h.scoped and h.id == 1
    g = LK.acquire(c, [LK.ip_scope(c), LK.pcs_scope(0x03000000)], mode="guard", label="PCS otonom test")
    link = LK.acquire(c, None, label="Hat yakalama")
    g.release()
    g.release()                                    # ikinci kez: etkisiz
    link.release()
    assert c.calls == [
        ("lock", "A429_0", "exclusive", "RX okuma"), ("unlock", 1),
        ("lock", ["A429_0", {"addr": 0x03000000, "size": LK.PCS_WINDOW}], "guard", "PCS otonom test"),
        ("lock", None, None, "Hat yakalama"), ("unlock", 2), ("unlock", 3)]


def test_old_studio_nested_locks_keep_the_outer_one():
    c = OldStudio()
    outer = LK.acquire(c, None, label="Self-test")            # tüm hat
    inner = LK.acquire(c, "A429_0", label="RX okuma")         # eski Studio: yine tüm hat, iç içe
    assert LK.acquire(c, "A429_0", mode="guard").held is False  # guard yok: kimse engellenmez
    inner.release()
    assert c.calls == ["lock"]                                # dıştaki kilit hâlâ tutuluyor
    outer.release()
    assert c.calls == ["lock", "unlock"]


def test_no_lock_api():
    h = LK.acquire(object(), "X")
    assert not h.held
    h.release()
