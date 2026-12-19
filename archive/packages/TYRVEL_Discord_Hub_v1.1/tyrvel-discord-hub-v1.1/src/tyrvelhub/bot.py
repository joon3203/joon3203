"""Discord slash-command adapter for TYRVEL Hub. Payments are NOT processed."""
from __future__ import annotations

from datetime import datetime
import logging
import os
from pathlib import Path

import discord
from discord import app_commands
from discord.ext import commands
from dotenv import load_dotenv

from .store import DomainError, KST, NEXT_STATES, Store

LOG = logging.getLogger('tyrvelhub')


def create_bot(store: Store, guild_id: int | None = None) -> commands.Bot:
    class HubBot(commands.Bot):
        async def setup_hook(self) -> None:
            if guild_id:
                guild = discord.Object(id=guild_id)
                self.tree.copy_global_to(guild=guild)
                commands_synced = await self.tree.sync(guild=guild)
            else:
                commands_synced = await self.tree.sync()
            LOG.info('명령어 %d개 동기화됨', len(commands_synced))

    bot = HubBot(command_prefix=commands.when_mentioned, intents=discord.Intents.default(),
                 allowed_mentions=discord.AllowedMentions.none())

    def gid(interaction: discord.Interaction) -> int:
        if interaction.guild_id is None:
            raise DomainError('서버 내에서만 사용할 수 있습니다.')
        return interaction.guild_id

    def admin(interaction: discord.Interaction) -> int:
        guild = gid(interaction)
        member = interaction.user
        if not isinstance(member, discord.Member) or not member.guild_permissions.manage_guild:
            raise DomainError('서버 관리 권한(Manage Server)이 필요합니다.')
        return guild

    def line_order(order: dict) -> str:
        return (f"`#{order['id']}` {discord.utils.escape_markdown(order['product_name'])} "
                f"×{order['quantity']} · {order['quantity']*order['unit_price_krw']:,}원 "
                f"· **{order['status']}**")

    @bot.event
    async def on_ready() -> None:
        LOG.info('연결: %s (%s)', bot.user, bot.user.id if bot.user else 'unknown')

    @bot.tree.error
    async def on_app_command_error(interaction: discord.Interaction, error: app_commands.AppCommandError) -> None:
        root = getattr(error, 'original', error)
        if isinstance(root, DomainError):
            message = f'⚠️ {root}'
        elif isinstance(error, app_commands.MissingPermissions):
            message = '⚠️ 서버 관리 권한이 필요합니다.'
        else:
            LOG.exception('Slash command failed', exc_info=(type(error), error, error.__traceback__))
            message = '일시적인 오류가 발생했습니다. 운영자에게 알려주세요.'
        try:
            if interaction.response.is_done():
                await interaction.followup.send(message, ephemeral=True)
            else:
                await interaction.response.send_message(message, ephemeral=True)
        except discord.HTTPException:
            LOG.warning('오류 응답 전송 실패')

    @bot.tree.command(name='hub', description='TYRVEL Hub 사용 안내')
    @app_commands.guild_only()
    async def hub(interaction: discord.Interaction) -> None:
        gid(interaction)
        text = (
            '**TYRVEL Hub v1.1** 🎮\n'
            '**친목** `/checkin` `/leaderboard` `/profile` `/events` `/event_join` `/event_leave`\n'
            '**상품** `/shop` `/order` `/myorders` `/order_cancel`\n'
            '**후원** `/donate` (외부 링크, 결제 확인 자동화 없음)\n'
            '**개인정보** `/delete_checkins`\n'
            '**운영자** `/product_add` `/product_toggle` `/orders_admin` `/order_update` '
            '`/event_create` `/event_cancel` `/donation_set` `/notification_set` `/hub_stats` `/community_setup`\n\n'
            '구매 신청은 주문 접수이며 **결제 완료가 아닙니다.** 계정 대여 등 권리 침해 상품은 등록하지 마세요.'
        )
        await interaction.response.send_message(text, ephemeral=True)

    @bot.tree.command(name='checkin', description='오늘의 친목 출석 (하루 한 번, 한국 시간 기준)')
    @app_commands.guild_only()
    async def checkin(interaction: discord.Interaction) -> None:
        new, total = store.checkin(gid(interaction), interaction.user.id)
        await interaction.response.send_message(
            ('✅ 출석 완료!' if new else '이미 오늘 출석했어요.') + f' 누적 출석 {total}일 · `/profile`에서 레벨을 확인하세요.', ephemeral=True)

    @bot.tree.command(name='leaderboard', description='서버 누적 출석 순위 확인')
    @app_commands.guild_only()
    async def leaderboard(interaction: discord.Interaction) -> None:
        rows = store.leaderboard(gid(interaction))
        lines = [f"{i}. <@{r['user_id']}> · {r['checkin_count']}일" for i, r in enumerate(rows, 1)]
        await interaction.response.send_message('🏆 **출석 순위**\n' + ('\n'.join(lines) or '아직 기록이 없습니다.'),
                                                allowed_mentions=discord.AllowedMentions.none())

    @bot.tree.command(name='profile', description='내 출석 레벨, 연속 출석, 순위 보기')
    @app_commands.guild_only()
    async def profile(interaction: discord.Interaction) -> None:
        data = store.user_profile(gid(interaction), interaction.user.id)
        rank = f"{data['rank']}위" if data['rank'] is not None else '기록 없음'
        await interaction.response.send_message(
            f"🎖️ **내 TYRVEL 프로필**\n"
            f"레벨: **{data['level']}** · 경험치: **{data['xp']} XP**\n"
            f"누적 출석: **{data['days']}일** · 연속 출석: **{data['streak']}일**\n"
            f"서버 출석 순위: **{rank}**\n"
            f"다음 레벨까지 **{data['days_to_next_level']}일** 출석이 필요합니다.\n"
            '※ 경험치는 출석 1일당 10점이며, 실제 화폐·재화로 교환되지 않습니다.',
            ephemeral=True)

    @bot.tree.command(name='delete_checkins', description='내 출석 기록을 삭제합니다')
    @app_commands.guild_only()
    async def delete_checkins(interaction: discord.Interaction) -> None:
        n = store.delete_checkins(gid(interaction), interaction.user.id)
        await interaction.response.send_message(f'내 출석 기록 {n}건을 삭제했습니다. 주문 기록은 포함되지 않습니다.', ephemeral=True)

    @bot.tree.command(name='shop', description='현재 판매 중인 상품 확인')
    @app_commands.guild_only()
    async def shop(interaction: discord.Interaction) -> None:
        items = store.products(gid(interaction))
        if not items:
            await interaction.response.send_message('현재 등록된 상품이 없습니다.', ephemeral=True)
            return
        embed = discord.Embed(title='🛍️ TYRVEL 상점', description='구매 신청: `/order 상품번호 수량`\n결제는 별도 안내되며 자동 청구되지 않습니다.', color=0x5865F2)
        for p in items:
            embed.add_field(name=f"#{p['id']} {p['name']} · {p['price_krw']:,}원",
                            value=p['description'][:450] or '설명 없음', inline=False)
        await interaction.response.send_message(embed=embed, ephemeral=True)

    @bot.tree.command(name='order', description='상품 주문 신청 (결제되지 않음)')
    @app_commands.describe(product_id='상점에서 확인한 상품번호', quantity='구매 수량 (1~10)')
    @app_commands.guild_only()
    async def order(interaction: discord.Interaction, product_id: int, quantity: app_commands.Range[int, 1, 10] = 1) -> None:
        o = store.create_order(gid(interaction), interaction.user.id, product_id, quantity)
        await interaction.response.send_message(
            f"✅ 주문 신청 `#{o['id']}` 접수 · {o['unit_price_krw'] * o['quantity']:,}원\n"
            '아직 결제되지 않았습니다. 운영자가 신청을 확인하고 결제·납품 방법을 별도로 안내합니다.\n'
            '현재 상태: `requested`. `/myorders`에서 조회하세요.', ephemeral=True)
        channel_id = store.order_channel_id(gid(interaction))
        if channel_id and interaction.guild:
            channel = interaction.guild.get_channel(channel_id)
            if isinstance(channel, discord.TextChannel):
                try:
                    await channel.send(
                        f"📬 신규 주문 `#{o['id']}` · 상품 #{product_id} ×{quantity} "
                        f"· {o['unit_price_krw'] * o['quantity']:,}원 · 신청자 <@{interaction.user.id}>",
                        allowed_mentions=discord.AllowedMentions.none())
                except discord.HTTPException:
                    LOG.warning('신규 주문 알림 전송 실패: guild=%s channel=%s', gid(interaction), channel_id)

    @bot.tree.command(name='myorders', description='내 주문 최근 10건 확인')
    @app_commands.guild_only()
    async def myorders(interaction: discord.Interaction) -> None:
        rows = store.list_orders(gid(interaction), user_id=interaction.user.id)
        await interaction.response.send_message('📦 **내 주문**\n' + ('\n'.join(map(line_order, rows)) or '주문이 없습니다.'), ephemeral=True)

    @bot.tree.command(name='order_cancel', description='미결제 본인 주문 취소')
    @app_commands.guild_only()
    async def order_cancel(interaction: discord.Interaction, order_id: int) -> None:
        store.cancel_my_order(gid(interaction), interaction.user.id, order_id)
        await interaction.response.send_message(f'주문 #{order_id} 취소 완료. 이미 결제한 경우 운영자에게 환불을 요청하세요.', ephemeral=True)

    @bot.tree.command(name='donate', description='운영자가 등록한 외부 후원 페이지 열기')
    @app_commands.guild_only()
    async def donate(interaction: discord.Interaction) -> None:
        url = store.donation_url(gid(interaction))
        if not url:
            await interaction.response.send_message('후원 링크가 아직 설정되지 않았습니다.', ephemeral=True)
            return
        view = discord.ui.View(timeout=180)
        view.add_item(discord.ui.Button(label='후원 페이지 열기', style=discord.ButtonStyle.link, url=url))
        await interaction.response.send_message('💜 후원은 선택 사항입니다. 결제·환불 조건은 연결된 외부 서비스에서 확인해 주세요.\n봇이 후원 여부를 추적하거나 자동 승인하지 않습니다.',
                                                ephemeral=True, view=view)

    @bot.tree.command(name='events', description='예정된 친목 이벤트 확인')
    @app_commands.guild_only()
    async def events(interaction: discord.Interaction) -> None:
        rows = store.upcoming_events(gid(interaction))
        lines = []
        for e in rows:
            local = datetime.fromisoformat(e['starts_at_utc']).astimezone(KST).strftime('%m/%d %H:%M')
            title = discord.utils.escape_markdown(e['title'])
            lines.append(f"`#{e['id']}` **{title}** · {local} KST · {e['attendees']}/{e['capacity']}명")
        await interaction.response.send_message('🎉 **예정된 이벤트**\n' + ('\n'.join(lines) or '예정된 일정이 없습니다.'),
                                                ephemeral=True)

    @bot.tree.command(name='event_join', description='친목 이벤트 참여 신청')
    @app_commands.guild_only()
    async def event_join(interaction: discord.Interaction, event_id: int) -> None:
        count, capacity = store.join_event(gid(interaction), event_id, interaction.user.id)
        await interaction.response.send_message(f'✅ 이벤트 #{event_id} 신청 완료 ({count}/{capacity}명)', ephemeral=True)

    @bot.tree.command(name='event_leave', description='친목 이벤트 신청 취소')
    @app_commands.guild_only()
    async def event_leave(interaction: discord.Interaction, event_id: int) -> None:
        store.leave_event(gid(interaction), event_id, interaction.user.id)
        await interaction.response.send_message(f'이벤트 #{event_id} 참여 신청을 취소했습니다.', ephemeral=True)

    @bot.tree.command(name='product_add', description='새 상품 등록 (서버 관리자 전용)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def product_add(interaction: discord.Interaction, name: str, description: str,
                          price_krw: app_commands.Range[int, 0, 9999999]) -> None:
        product_id = store.add_product(admin(interaction), name, description, price_krw)
        await interaction.response.send_message(f'✅ 상품 #{product_id} 등록 완료', ephemeral=True)

    @bot.tree.command(name='product_toggle', description='상품 공개/비공개 변경 (관리자)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def product_toggle(interaction: discord.Interaction, product_id: int, active: bool) -> None:
        store.toggle_product(admin(interaction), product_id, active)
        await interaction.response.send_message(f'상품 #{product_id}: {"판매 중" if active else "판매 중지"}', ephemeral=True)

    @bot.tree.command(name='orders_admin', description='서버 최근 주문 10건 확인 (관리자)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def orders_admin(interaction: discord.Interaction) -> None:
        rows = store.list_orders(admin(interaction))
        lines = [line_order(r) + f" · 신청자 <@{r['user_id']}>" for r in rows]
        await interaction.response.send_message('🧾 **최근 주문**\n' + ('\n'.join(lines) or '주문이 없습니다.'),
                                                ephemeral=True, allowed_mentions=discord.AllowedMentions.none())

    @bot.tree.command(name='order_update', description='주문 상태 수동 변경 (관리자)')
    @app_commands.describe(new_status='새 상태; paid는 실제 결제 확인 후에만 사용')
    @app_commands.choices(new_status=[
        app_commands.Choice(name='accepted - 접수 확인', value='accepted'),
        app_commands.Choice(name='awaiting_payment - 결제 안내', value='awaiting_payment'),
        app_commands.Choice(name='paid - 실제 입금 확인', value='paid'),
        app_commands.Choice(name='fulfilled - 납품 완료', value='fulfilled'),
        app_commands.Choice(name='cancelled - 취소', value='cancelled'),
        app_commands.Choice(name='refunded - 환불 확인', value='refunded'),
    ])
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def order_update(interaction: discord.Interaction, order_id: int, new_status: app_commands.Choice[str]) -> None:
        guild = admin(interaction)
        result = store.update_order(guild, order_id, new_status.value)
        await interaction.response.send_message(
            f"주문 #{result['id']} → **{result['status']}**\n"
            '주의: 이 변경은 실제 결제·환불을 실행하지 않습니다. 외부 결제 사실을 직접 확인해야 합니다.', ephemeral=True)

    @bot.tree.command(name='donation_set', description='외부 HTTPS 후원 페이지 설정 (관리자)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def donation_set(interaction: discord.Interaction, url: str) -> None:
        store.set_donation_url(admin(interaction), url)
        await interaction.response.send_message('✅ 후원 URL 등록 완료. 링크의 약관 및 권한을 반드시 확인하세요.', ephemeral=True)

    @bot.tree.command(name='notification_set', description='신규 주문 알림 채널 설정 (관리자)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def notification_set(interaction: discord.Interaction, channel: discord.TextChannel) -> None:
        guild = admin(interaction)
        store.set_order_channel(guild, channel.id)
        await interaction.response.send_message(
            f'✅ 신규 주문을 {channel.mention} 채널로 알립니다. 관리자만 볼 수 있는 채널을 사용하세요.\n'
            '봇에 View Channel 및 Send Messages 권한을 부여해야 합니다.', ephemeral=True)

    @bot.tree.command(name='event_create', description='친목 일정 생성 (관리자)')
    @app_commands.describe(starts_kst='한국 시간: YYYY-MM-DD HH:MM', capacity='최대 참여 인원 (2~200)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def event_create(interaction: discord.Interaction, title: str, starts_kst: str,
                           capacity: app_commands.Range[int, 2, 200] = 20) -> None:
        guild = admin(interaction)
        try:
            when = datetime.strptime(starts_kst, '%Y-%m-%d %H:%M').replace(tzinfo=KST)
        except ValueError as exc:
            raise DomainError('시간은 YYYY-MM-DD HH:MM 형식으로 입력하세요.') from exc
        event_id = store.create_event(guild, interaction.user.id, title, when, capacity)
        await interaction.response.send_message(f'✅ 이벤트 #{event_id} 생성 완료. `/events`에서 확인할 수 있습니다.', ephemeral=True)

    @bot.tree.command(name='event_cancel', description='친목 일정 취소 (관리자)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def event_cancel(interaction: discord.Interaction, event_id: int) -> None:
        store.cancel_event(admin(interaction), event_id)
        await interaction.response.send_message(f'이벤트 #{event_id} 취소 완료', ephemeral=True)

    @bot.tree.command(name='community_setup', description='TYRVEL 기본 채널 구성 미리보기·생성 (관리자)')
    @app_commands.describe(apply='false: 미리보기, true: 실제 채널 생성')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def community_setup(interaction: discord.Interaction, apply: bool = False) -> None:
        guild_id = admin(interaction)
        if not apply:
            await interaction.response.send_message(
                '🏗️ **TYRVEL HUB 채널 구성 미리보기**\n'
                '카테고리: `TYRVEL HUB`\n'
                '공개: `welcome` · `general` · `events` · `shop`\n'
                '운영진 전용: `order-admin` (새로 만들 때만 비공개 권한 설정)\n'
                '기존 채널 삭제·이름 변경 없이 **없는 채널만 생성**합니다.\n'
                '실제 생성은 `/community_setup apply:true`로 실행하세요.\n'
                '봇에 **채널 관리(Manage Channels)** 권한이 필요합니다.', ephemeral=True)
            return
        if not interaction.app_permissions.manage_channels:
            raise DomainError('봇에 채널 관리(Manage Channels) 권한이 필요합니다. 관리자 권한 전체 부여는 권장하지 않습니다.')
        guild = interaction.guild
        if guild is None:
            raise DomainError('서버 안에서만 실행할 수 있습니다.')
        await interaction.response.defer(ephemeral=True, thinking=True)
        category = discord.utils.get(guild.categories, name='TYRVEL HUB')
        created: list[str] = []
        if category is None:
            category = await guild.create_category('TYRVEL HUB', reason='TYRVEL community_setup requested by server manager')
            created.append('카테고리')
        for name, topic in (
            ('welcome', '환영합니다! 서버 규칙과 안내를 확인하세요.'),
            ('general', '자유롭게 이야기하는 친목 공간입니다.'),
            ('events', '커뮤니티 모임과 이벤트를 공유합니다.'),
            ('shop', '상품을 알아보려면 /shop, 주문은 /order 를 사용하세요. 자동 결제는 지원하지 않습니다.'),
        ):
            if discord.utils.get(category.text_channels, name=name) is None:
                await guild.create_text_channel(name, category=category, topic=topic,
                                                reason='TYRVEL community_setup requested by server manager')
                created.append('#' + name)
        # Never repurpose a pre-existing channel for private order notifications:
        # its permission overwrites might reveal buyer/order data.
        if discord.utils.get(category.text_channels, name='order-admin') is None:
            overwrites = {guild.default_role: discord.PermissionOverwrite(view_channel=False)}
            if guild.me is not None:
                overwrites[guild.me] = discord.PermissionOverwrite(
                    view_channel=True, send_messages=True, read_message_history=True)
            for role in guild.roles:
                if not role.is_default() and (role.permissions.administrator or role.permissions.manage_guild):
                    overwrites[role] = discord.PermissionOverwrite(
                        view_channel=True, send_messages=True, read_message_history=True)
            channel = await guild.create_text_channel(
                'order-admin', category=category, overwrites=overwrites,
                topic='주문 알림에는 Discord 사용자 ID와 구매정보가 포함될 수 있습니다.',
                reason='TYRVEL private order channel requested by server manager')
            store.set_order_channel(guild_id, channel.id)
            created.append('#order-admin (비공개·주문 알림 연결됨)')
        await interaction.followup.send(
            ('✅ 생성됨: ' + ', '.join(created) if created else '변경사항 없음: 기존 채널 유지') +
            '\n🔒 운영진 전용 채널의 **실제 열람 권한을 직접 확인**하세요. '
            '기존 `order-admin` 채널은 자동으로 알림 채널에 연결하지 않습니다.', ephemeral=True)

    @bot.tree.command(name='hub_stats', description='상점 운영 지표 (관리자)')
    @app_commands.default_permissions(manage_guild=True)
    @app_commands.guild_only()
    async def hub_stats(interaction: discord.Interaction) -> None:
        data = store.metrics(admin(interaction))
        statuses = ' / '.join(f'{key}: {value}' for key, value in data['order_statuses'].items()) or '없음'
        await interaction.response.send_message(
            f"📊 **TYRVEL Hub 현황**\n판매 중 상품: {data['active_products']}개\n"
            f"출석 경험 사용자: {data['unique_checkins']}명\n주문 현황: {statuses}\n"
            f"수동 결제 확인 금액 합계: {data['tracked_paid_value']:,}원\n"
            '※ 실제 매출이나 회계 금액을 자동 검증하지 않습니다. 환불·수수료·세금 제외.', ephemeral=True)

    return bot


def main() -> None:
    load_dotenv()
    logging.basicConfig(level=os.environ.get('LOG_LEVEL', 'INFO').upper(), format='%(asctime)s %(levelname)s %(message)s')
    token = os.environ.get('DISCORD_BOT_TOKEN', '').strip()
    if not token:
        raise SystemExit('DISCORD_BOT_TOKEN 환경변수가 필요합니다. .env.example을 참고하세요.')
    guild_string = os.environ.get('DISCORD_GUILD_ID', '').strip()
    try:
        guild = int(guild_string) if guild_string else None
    except ValueError as exc:
        raise SystemExit('DISCORD_GUILD_ID는 숫자여야 합니다.') from exc
    store = Store(os.environ.get('DATABASE_PATH', 'data/tyrvel.sqlite3'))
    bot = create_bot(store, guild_id=guild)
    bot.run(token, log_handler=None)


if __name__ == '__main__':
    main()
