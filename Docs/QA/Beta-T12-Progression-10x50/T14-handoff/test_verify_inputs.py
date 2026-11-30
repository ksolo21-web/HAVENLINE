import json
import os
import unittest
from pathlib import Path

from verify_inputs import ALLOWED_T14, NATIVE_EXPECTED, blob_id, classify, digest, parse_packet, prepare

class ReceiptTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = Path(os.environ["T12_PLAN"]).read_bytes()
        cls.contract = Path(os.environ["T12_CONSUMER"]).read_bytes()
        cls.captures = {k:Path(os.environ["T12_"+k.upper()]).read_bytes() for k in NATIVE_EXPECTED}

    def verdict(self):
        return prepare(self.plan,self.contract,self.captures)

    def test_old_completed_trial_is_only_native_evidence(self):
        self.assertEqual(self.verdict()["native_preview_witnesses"]["archived_earned"]["native_trial_level"],2)
        self.assertFalse(self.verdict()["campaign_snapshot_emitted"])

    def test_old_earned_sale_without_continue_not_upgraded(self):
        self.assertEqual(self.verdict()["native_preview_witnesses"]["archived_no_continue"]["native_trial_level"],1)

    def test_same_level_does_not_identify_same_history(self):
        rows=self.verdict()["native_preview_witnesses"]
        self.assertIs(rows["retained_legacy"]["legacy_preview_flag"],True)
        self.assertIs(rows["current_earned"]["legacy_preview_flag"],False)

    def test_t14_consumer_boundary_is_retained_without_campaign_grants(self):
        r=self.verdict()
        self.assertEqual(r["t14_consumer_reads_after_reconciliation"],ALLOWED_T14)
        self.assertFalse(r["campaign_level_id_mapped"])
        self.assertFalse(r["authoritative_gate_advanced"])

    def test_unknown_capture_is_refused(self):
        with self.assertRaises(ValueError):
            classify("unknown",self.captures["archived_earned"])

    def test_two_real_level2_receipts_cannot_be_swapped(self):
        c={**self.captures,"current_earned":self.captures["retained_legacy"]}
        with self.assertRaisesRegex(ValueError,"exact captured witness"):
            prepare(self.plan,self.contract,c)

    def test_tampered_packet_digest_refused(self):
        wrapper=json.loads(self.captures["archived_earned"])
        wrapper["payload"]+=" "
        with self.assertRaisesRegex(ValueError,"checksum"):
            parse_packet(json.dumps(wrapper).encode())

    def test_recomputed_digest_does_not_let_modified_evidence_through(self):
        wrapper=json.loads(self.captures["archived_earned"])
        wrapper["payload"]+=" "
        wrapper["sha256"]=digest(wrapper["payload"].encode())
        changed=json.dumps(wrapper).encode()
        self.assertEqual(parse_packet(changed)["version"],6)
        with self.assertRaisesRegex(ValueError,"exact captured witness"):
            classify("archived_earned",changed)

    def test_unknown_native_envelope_refused(self):
        with self.assertRaises(ValueError):
            parse_packet(b'{"format":2}')

    def test_source_edits_even_whitespace_are_refused_until_reconciled(self):
        self.assertEqual(len(blob_id(self.contract)),40)
        with self.assertRaisesRegex(ValueError,"consumer pin"):
            prepare(self.plan,self.contract+b" ",self.captures)
        with self.assertRaisesRegex(ValueError,"topology pin"):
            prepare(self.plan+b" ",self.contract,self.captures)

    def test_missing_input_set_fails_closed(self):
        with self.assertRaisesRegex(ValueError,"four distinct"):
            prepare(self.plan,self.contract,{})
