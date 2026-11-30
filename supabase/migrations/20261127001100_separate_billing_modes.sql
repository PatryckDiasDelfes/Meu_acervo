drop index system.one_mp_open_subscription;
create unique index one_mp_open_subscription on system.mp_subscriptions(owner_id,test_mode)
where status not in ('cancelled','failed');
