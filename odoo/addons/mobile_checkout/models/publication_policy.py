from datetime import timedelta


def is_new_publication(published_at, days, now):
    """UTC-naive instants as used by Odoo; no writes or implicit publication."""
    if type(days) is not int or not 0 <= days <= 365:
        raise ValueError('New publication duration must be 0–365 days')
    return bool(published_at and days and published_at <= now < published_at + timedelta(days=days))
