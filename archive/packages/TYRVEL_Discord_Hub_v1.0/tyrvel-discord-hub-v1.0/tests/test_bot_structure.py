"""Dependency-free static checks; not a substitute for a live Discord smoke test."""
import ast
from pathlib import Path
import unittest

BOT_SOURCE = Path(__file__).resolve().parents[1] / 'src' / 'tyrvelhub' / 'bot.py'


class BotStructureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = BOT_SOURCE.read_text(encoding='utf-8')
        cls.syntax = ast.parse(cls.source)

    def test_21_distinct_commands(self):
        names = []
        for node in ast.walk(self.syntax):
            if isinstance(node, ast.AsyncFunctionDef):
                for deco in node.decorator_list:
                    if isinstance(deco, ast.Call) and isinstance(deco.func, ast.Attribute) and deco.func.attr == 'command':
                        for kw in deco.keywords:
                            if kw.arg == 'name' and isinstance(kw.value, ast.Constant):
                                names.append(kw.value.value)
        self.assertEqual(len(names), 21)
        self.assertEqual(len(set(names)), 21)

    def test_admin_commands_reverify_permissions(self):
        admin_commands = ('product_add', 'product_toggle', 'orders_admin', 'order_update',
                          'donation_set', 'notification_set', 'event_create', 'event_cancel', 'hub_stats')
        funcs = {node.name: node for node in ast.walk(self.syntax) if isinstance(node, ast.AsyncFunctionDef)}
        for name in admin_commands:
            with self.subTest(command=name):
                node = funcs[name]
                self.assertIn('admin(interaction)', ast.unparse(node))
                self.assertIn('default_permissions(manage_guild=True)', ast.unparse(node))

    def test_mentions_disabled(self):
        self.assertIn('allowed_mentions=discord.AllowedMentions.none()', self.source)


if __name__ == '__main__':
    unittest.main()
