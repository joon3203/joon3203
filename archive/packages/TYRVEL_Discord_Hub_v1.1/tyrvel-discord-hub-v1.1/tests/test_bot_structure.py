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

    def test_23_distinct_commands(self):
        names = []
        for node in ast.walk(self.syntax):
            if isinstance(node, ast.AsyncFunctionDef):
                for deco in node.decorator_list:
                    if isinstance(deco, ast.Call) and isinstance(deco.func, ast.Attribute) and deco.func.attr == 'command':
                        for kw in deco.keywords:
                            if kw.arg == 'name' and isinstance(kw.value, ast.Constant):
                                names.append(kw.value.value)
        self.assertEqual(len(names), 23)
        self.assertEqual(len(set(names)), 23)

    def test_admin_commands_reverify_permissions(self):
        admin_commands = ('product_add', 'product_toggle', 'orders_admin', 'order_update',
                          'donation_set', 'notification_set', 'event_create', 'event_cancel', 'hub_stats', 'community_setup')
        funcs = {node.name: node for node in ast.walk(self.syntax) if isinstance(node, ast.AsyncFunctionDef)}
        for name in admin_commands:
            with self.subTest(command=name):
                node = funcs[name]
                self.assertIn('admin(interaction)', ast.unparse(node))
                self.assertIn('default_permissions(manage_guild=True)', ast.unparse(node))

    def test_setup_is_opt_in_and_private_orders_not_reused(self):
        self.assertIn('apply: bool = False', self.source)
        self.assertIn("'order-admin'", self.source)
        self.assertIn('view_channel=False', self.source)
        self.assertIn("if discord.utils.get(category.text_channels, name='order-admin') is None:", self.source)

    def test_mentions_disabled(self):
        self.assertIn('allowed_mentions=discord.AllowedMentions.none()', self.source)


if __name__ == '__main__':
    unittest.main()
