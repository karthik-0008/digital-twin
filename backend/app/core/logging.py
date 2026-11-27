import logging


def configure_logging(level: str = "INFO") -> None:
    # Never log personal data (measurements, emails, tokens).
    logging.basicConfig(
        level=getattr(logging, level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )