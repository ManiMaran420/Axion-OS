#!/usr/bin/env python3
"""Offline checks for production routing configuration (no network changes)."""
import ipaddress
from pathlib import Path
import runpy
import subprocess
import unittest
from unittest.mock import patch

M = runpy.run_path(str(Path(__file__).with_name("r3-production")))

class ProductionTests(unittest.TestCase):
    def test_subnets_and_metrics(self):
        nets = []
        for _, _, host, peer, table, metric in M["LINKS"][1:]:
            net = ipaddress.ip_network(host + "/30", strict=False)
            self.assertIn(ipaddress.ip_address(peer), net.hosts())
            self.assertNotEqual(host, peer)
            self.assertNotIn(net, nets)
            nets.append(net)
        self.assertEqual([x[-1] for x in M["LINKS"][1:]], [10, 20])

    def test_router_configs(self):
        conf = M["router_configs"]()
        self.assertIn("192.168.60.1", conf["network"])
        self.assertIn("192.168.61.1", conf["network"])
        self.assertIn("option start '100'", conf["dhcp"])
        self.assertIn("option limit '100'", conf["dhcp"])
        self.assertIn("option ignore '1'", conf["dhcp"])
        self.assertIn("option masq '1'", conf["firewall"])
        self.assertIn("option forward 'REJECT'", conf["firewall"])

    def test_idempotent_rule(self):
        seen = []
        def fake(*args, **kwargs):
            seen.append(args)
            return subprocess.CompletedProcess(args, 0,
                "16100: from all iif axwifi-host lookup 161\n", "")
        env = M["rule"].__globals__
        with patch.dict(env, {"run": fake}):
            M["rule"](["pref", "16100", "iif", "axwifi-host", "lookup", "161"])
            self.assertEqual(len(seen), 1)
            with self.assertRaises(RuntimeError):
                M["rule"](["pref", "16100", "iif", "wrong", "lookup", "161"])

    def test_source_rule(self):
        def fake(pid, *args, **kwargs):
            return subprocess.CompletedProcess(args, 0,
                "16200: from 172.31.60.6 lookup 162\n", "")
        with patch.dict(M["rule"].__globals__, {"ns": fake}):
            M["rule"](["pref", "16200", "from", "172.31.60.6/32", "lookup", "162"], 123)

if __name__ == "__main__":
    unittest.main()
