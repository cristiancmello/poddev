import unittest

from compose_status import compose_labels, host_access_url


class ComposeLabelsTests(unittest.TestCase):
    def test_normalizes_mapping_labels(self):
        self.assertEqual(
            compose_labels({"poddev.host-access.15672": "http"}),
            {"poddev.host-access.15672": "http"},
        )

    def test_normalizes_list_labels(self):
        self.assertEqual(
            compose_labels(["poddev.host-access.15672=http", "example.flag"]),
            {"poddev.host-access.15672": "http", "example.flag": ""},
        )


class HostAccessUrlTests(unittest.TestCase):
    def test_explicit_label_supports_nonstandard_port_and_service_name(self):
        url = host_access_url(
            "some-service", "15672", "localhost", "25672", "tcp",
            {"poddev.host-access.15672": "http"},
        )
        self.assertEqual(url, "http://localhost:25672")

    def test_explicit_label_takes_precedence_over_port_heuristics(self):
        url = host_access_url(
            "some-service", "8080", "localhost", "8080", "tcp",
            {"poddev.host-access.8080": "https"},
        )
        self.assertEqual(url, "https://localhost:8080")

    def test_detects_conventional_web_target_on_custom_host_port(self):
        url = host_access_url("some-service", "80", "localhost", "18080", "tcp")
        self.assertEqual(url, "http://localhost:18080")

    def test_does_not_guess_unknown_application_protocol(self):
        url = host_access_url("some-service", "15672", "localhost", "25672", "tcp")
        self.assertIsNone(url)

    def test_does_not_create_web_link_for_udp(self):
        url = host_access_url(
            "some-service", "15672", "localhost", "25672", "udp",
            {"poddev.host-access.15672": "http"},
        )
        self.assertIsNone(url)


if __name__ == "__main__":
    unittest.main()
