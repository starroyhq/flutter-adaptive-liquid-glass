"""Check the native gate's coverage and skip policy without an Xcode host."""

import importlib.util
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "native_interaction", Path(__file__).with_name("native-interaction.py")
)
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)


def case(name, result="Passed", reason=None):
    node = {"nodeType": "Test Case", "nodeIdentifier": name + "()", "result": result}
    if reason is not None:
        node["children"] = [{"nodeType": "Skip Message", "name": "Test skipped - " + reason}]
    return node


class NativeInteractionTests(unittest.TestCase):
    def test_targets_and_suites(self):
        controls = gate.tests_for("controls")
        palette = gate.tests_for("palette")
        self.assertTrue(controls.isdisjoint(palette))
        self.assertEqual(len(palette), 8)
        self.assertIn("NativeAccessibilityUITests/testCatalogPickersRenderAfterNativeTabRecreation", controls)
        self.assertIn("NativeAccessibilityUITests/testCatalogColorPickerReopensAfterNativeTabRecreation", palette)
        self.assertIn("MenuDeliveryTests/testButtonCommitsBeforeDismissalInEitherCallbackOrder", controls)
        for test in controls | palette:
            target = "RunnerTests" if test.startswith("MenuDeliveryTests/") else "RunnerUITests"
            self.assertEqual(gate.test_selector(test), f"-only-testing:{target}/{test}")

    def results(self, cases, suite="palette"):
        data = {"testNodes": [{"nodeType": "Test Suite", "children": cases}]}
        with patch.object(gate, "result_json", return_value=data):
            return gate.require_complete_results(None, {"a", "b"}, suite)

    def test_only_the_known_first_use_skip_is_allowed(self):
        skip = case("b", "Skipped", gate.FIRST_USE_SKIP)
        self.assertEqual(self.results([case("a"), skip])[0], "1/2 tests passed")
        with self.assertRaises(SystemExit):
            self.results([case("a"), skip], "controls")
        with self.assertRaises(SystemExit):
            self.results([case("a", "Skipped", gate.FIRST_USE_SKIP), skip])
        for reason in [None, "Picker missing", "Later palette did not appear"]:
            with self.subTest(reason=reason), self.assertRaises(SystemExit):
                self.results([case("a"), case("b", "Skipped", reason)])

    def test_incomplete_or_failed_suites_are_rejected(self):
        for cases in [
            [case("a")],
            [case("a"), case("b"), case("a")],
            [case("a"), case("c")],
            [case("a"), case("b", "Failed")],
        ]:
            with self.subTest(cases=cases), self.assertRaises(SystemExit):
                self.results(cases)

    def test_an_assertion_failure_prevents_a_simulator_retry(self):
        failures = [{"failureText": "kAXErrorIPCTimeout"}]
        with patch.object(gate, "result_json", return_value={"testFailures": failures}):
            self.assertTrue(gate.only_simulator_failures(Path(__file__)))
            failures.append({"failureText": "Expected a nonempty picker frame"})
            self.assertFalse(gate.only_simulator_failures(Path(__file__)))


if __name__ == "__main__":
    unittest.main()
