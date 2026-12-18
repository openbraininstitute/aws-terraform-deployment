import os
import json
import boto3
from datetime import datetime
from zoneinfo import ZoneInfo
from botocore.exceptions import BotoCoreError, ClientError
import urllib.request
import logging
from typing import Any, Dict, List, Optional

TEAMS_WEBHOOK_SECRET_NAME: str = 'TEAMS_WEBHOOK_SECRET_NAME'
TEAMS_WEBHOOK_SECRET_KEY_IMPORTANT_MESSAGES: str = 'TEAMS_WEBHOOK_SECRET_KEY'
TEAMS_WEBHOOK_SECRET_KEY_UNIMPORTANT_MESSAGES: str = 'TEAMS_WEBHOOK_SECRET_KEY_UNIMPORTANT'
DELIVERY_METRIC_NAMESPACE: str = 'TeamsDelivery'
DELIVERY_FAILURE_METRIC_NAME: str = 'DeliveryFailures'



logger: logging.Logger = logging.getLogger()
logger.setLevel(logging.INFO)

secrets_client = boto3.client('secretsmanager')


def report_delivery_failure() -> None:
    """Emit a CloudWatch metric so that an alarm can notify about failed deliveries."""
    try:
        boto3.client('cloudwatch').put_metric_data(
            Namespace=DELIVERY_METRIC_NAMESPACE,
            MetricData=[{
                'MetricName': DELIVERY_FAILURE_METRIC_NAME,
                'Dimensions': [{'Name': 'Source', 'Value': os.environ.get('UNIQUE_SHORT_NAME', 'unknown')}],
                'Value': 1,
                'Unit': 'Count',
            }],
        )
    except Exception:
        logger.exception("Failed to report the delivery failure metric")


def get_secret_by_name_and_key(env_var_with_name: str, env_var_with_key: str) -> str:
    if env_var_with_name not in os.environ:
        raise ValueError(f"Missing environment variable: {env_var_with_name}")
    secret_name: Optional[str] = os.environ.get(env_var_with_name)
    if not secret_name or secret_name.strip() == "":
        raise ValueError(f"Environment variable empty: {env_var_with_name}")
    if env_var_with_key not in os.environ:
        raise ValueError(f"Missing environment variable: {env_var_with_key}")
    secret_key: Optional[str] = os.environ.get(env_var_with_key)
    if not secret_key or secret_key.strip() == "":
        raise ValueError(f"Environment variable empty: {env_var_with_key}")
    try:
        secret_str = secrets_client.get_secret_value(SecretId=secret_name)['SecretString']
        secret_dict = json.loads(secret_str)
        return secret_dict[secret_key]
    except (ClientError, BotoCoreError) as e:
            logger.error(f"Failed to fetch secret {env_var_with_name} with key {env_var_with_key}", e, exc_info=True)
            raise


def parse_eventbridge_json_to_readable_message(msg: Dict[str,Any]) -> str:
    """ Parse the raw SNS message from EventBridge and convert it to a readable format."""
    if isinstance(msg, str):
        msg = json.loads(msg)
    # In case it's a cost anomaly message, don't bother with the original message but only log some fields
    if 'source' in msg and msg['source'] == 'aws.ce':
        logger.info("aws.ce message, cost anomaly => replacing the message")
        dimensionValue = msg['detail']['dimensionValue']
        totalActualSpend = msg['detail']['impact']['totalActualSpend']
        anomalyDetailsLink = msg['detail']['anomalyDetailsLink']
        dt_utc = datetime.fromisoformat(msg['time'])
        dt_swiss = dt_utc.astimezone(ZoneInfo("Europe/Zurich"))
        final_message = f"Swiss time: {dt_swiss}\n\n" + \
            f"Total actual spend: {totalActualSpend}\n\n" + \
            f"Anomaly details link: {anomalyDetailsLink}\n\n" + \
            f"Dimension value: {dimensionValue}\n\n"
        return final_message
    # In case it's a SES email message, also only keep certain fields
    if 'mail' in msg:
        logger.info("aws.ses message, email delivery => replacing the message")
        final_message = ""
        if 'eventType' in msg:
            event_type = msg['eventType']
            final_message = f"{final_message}Type: {event_type}\n\n"
        if 'bounce' in msg:
            bounce = msg['bounce']
            final_message = f"{final_message}Bounce type: {bounce.get('bounceType')}\n\n"
            final_message = f"{final_message}Bounce subtype: {bounce.get('bounceSubType')}\n\n"
        if 'delivery' in msg:
            delivery = msg['delivery']
            final_message = f"{final_message}SMTP response: {delivery.get('smtpResponse')}\n\n"
        if 'reject' in msg:
            reject = msg['reject']
            final_message = f"{final_message}Reject reason: {reject.get('reason')}\n\n"
        if 'complaint' in msg:
            complaint = msg['complaint']
            final_message = f"{final_message}Complaint sub type: {complaint.get('complaintSubType')}\n\n"
        if 'open' in msg:
            openmsg = msg['open']
            final_message = f"{final_message}User agent: {openmsg.get('userAgent')}\n\n"
        if 'failure' in msg: # rendering failures, currently rendering isn't used
            failure = msg['failure']
            final_message = f"{final_message}Template name: {failure.get('templateName')}\n\n"
            final_message = f"{final_message}Error message: {failure.get('errorMessage')}\n\n"
        if 'click' in msg:
            click = msg['click']
            final_message = f"{final_message}Link: {click.get('link')}\n\n"
            final_message = f"{final_message}User agent: {click.get('userAgent')}\n\n"
        if 'subscription' in msg: # currently not used at OBI
            subscription = msg['subscription']
            final_message = f"{final_message}Contact list: {subscription.get('contactList')}\n\n"
            final_message = f"{final_message}New topic prefs: {subscription.get('newTopicPreferences')}\n\n"
            final_message = f"{final_message}Old topic prefs: {subscription.get('oldTopicPreferences')}\n\n"
        if 'deliveryDelay' in msg:
            delivery_delay = msg['deliveryDelay']
            final_message = f"{final_message}Delay type: {delivery_delay.get('delayType')}\n\n"
            final_message = f"{final_message}Delayed recipients: {delivery_delay.get('delayedRecipients')}\n\n"
        mailmsg = msg['mail']
        if 'timestamp' in mailmsg:
            dt_utc = datetime.fromisoformat(mailmsg['timestamp'])
            dt_swiss = dt_utc.astimezone(ZoneInfo("Europe/Zurich"))
            final_message = f"{final_message}Swiss time: {dt_swiss}\n\n"
        if 'destination' in mailmsg:
            destination = mailmsg['destination']
            final_message = f"{final_message}Destination: {destination}\n\n"
        if 'commonHeaders' in mailmsg:
            if 'subject' in mailmsg['commonHeaders']:
                subject = mailmsg['commonHeaders']['subject']
                final_message = f"{final_message}Subject: {subject}\n\n"
            if 'to' in mailmsg['commonHeaders']:
                to = mailmsg['commonHeaders']['to']
                final_message = f"{final_message}To: {to}\n\n"
        return final_message
    else:
        # all other types of messages
        final_message: str = ""
        if "time" in msg:
            final_message += f"GMT time: {msg['time']}\n\n"
            dt_utc = datetime.fromisoformat(msg['time'])
            dt_swiss = dt_utc.astimezone(ZoneInfo("Europe/Zurich"))
            final_message += f"Swiss time: {dt_swiss}\n\n"
        final_message += f"Message:\n\n```\n{json.dumps(msg, indent=2)}\n```\n"
        return final_message


def parse_log_event_json_to_readable_message(msg: Dict[str,Any]) -> str:
    """Parse the raw SNS message from ECS and convert it to a readable format."""
    # { "time": "2025-10-22T11:26:49.598302+00:00",
    #   "level": "ERROR",
    #   "name": "notebook_service.backend.eks.kubernetes_client",
    #   "message": "pod found with name: user-scheduler-65768ff8c9-brktz - dries test",
    #   "extra": {},
    #   "exception": null }",
    messages: list[str] = []
    if 'AlarmName' in msg:
        logger.info("metrics alarm message => replacing the message")
        final_message = ""
        if 'AlarmName' in msg:
            final_message += f"Alarm name: {msg['AlarmName']}\n\n"
        if 'AlarmDescription' in msg:
            final_message += f"Alarm description: {msg['AlarmDescription']}\n\n"
        if 'NewStateValue' in msg:
            final_message += f"New state value: {msg['NewStateValue']}\n\n"
        if 'NewStateReason' in msg:
            final_message += f"New state reason: {msg['NewStateReason']}\n\n"
        if 'StateChangeTime' in msg:
            final_message += f"State change time: {msg['StateChangeTime']}\n\n"
        if 'OldStateValue' in msg:
            final_message += f"Old state value: {msg['OldStateValue']}\n\n"
        return final_message
    # Any other type of sns log message
    if "time" in msg:
        messages.append(f"GMT time: {msg['time']}")
        dt_utc = datetime.fromisoformat(msg['time'])
        dt_swiss = dt_utc.astimezone(ZoneInfo("Europe/Zurich"))
        messages.append(f"Swiss time: {dt_swiss}")
    if "name" in msg:
        messages.append(f"Name: {msg['name']}")
    if "message" in msg:
        messages.append(f"Message: {msg['message']}")
    if "exception" in msg:
        messages.append(f"Exception: {msg['exception']}")
    if extra := msg.get("extra"):
        if request_id := extra.get("request_id"):
            messages.append(f"Request id: {request_id}")
        if user_id := extra.get("user_id"):
            messages.append(f"User id: {user_id}")
    return "\n\n".join(messages)

def handle_eventbridge_cost_anomaly_event(event: Dict[str, Any], _) -> Dict[str, Any]:
    """Main Lambda handler for processing EventBridge AWS cost anomaly events."""
    return generic_handle_eventbridge_event_with_single_channel(event)


def handle_eventbridge_aws_error_event(event: Dict[str, Any], _) -> Dict[str, Any]:
    """Main Lambda handler for processing EventBridge AWS error events."""
    return generic_handle_eventbridge_event_with_single_channel(event)

def handle_eventbridge_ses_event(event: Dict[str, Any], _) -> Dict[str, Any]:
    """Main Lambda handler for processing EventBridge AWS error events."""
    return generic_handle_eventbridge_event_with_single_channel(event)


def generic_handle_eventbridge_event_with_single_channel(event: Dict[str, Any])  -> Dict[str, Any]:
    logger.info("Received eventbridge event: %s", json.dumps(event))
    try:
        webhook_url = get_secret_by_name_and_key(TEAMS_WEBHOOK_SECRET_NAME, TEAMS_WEBHOOK_SECRET_KEY_IMPORTANT_MESSAGES)
        records: List[Dict[str, Any]] = event.get("Records", [])

        for record in records:
            raw_sns_message = record.get("Sns", {}).get("Message", {})
            sns_message = parse_eventbridge_json_to_readable_message(raw_sns_message)
            logger.info("Processing SNS message: %s", sns_message[:500])  # limit log size
            send_to_teams(sns_message, webhook_url)

        return {"statusCode": 200, "body": "Messages sent to Teams."}
    
    except Exception as e:
        logger.error("Unhandled error in lambda_handler: %s", e, exc_info=True)
        report_delivery_failure()
        return {"statusCode": 500, "body": "Failed to process SNS messages."}


def is_important_sns_message(sns_message: Dict[str, Any], log_source_name: str) -> bool:
    """Check if the SNS message is important."""
    if 'message' in sns_message and 'installHook.js.map' in sns_message['message']:
        return False
    if 'message' in sns_message and 'NOT_AUTHENTICATED' in sns_message['message'] and log_source_name == 'entity_core':
        return False
    return True


def handle_log_event(event: Dict[str, Any], _) -> Dict[str, Any]:
    """Main Lambda handler for processing SNS events."""
    logger.info("Received log event: %s", json.dumps(event))

    try:
        webhook_url_important = get_secret_by_name_and_key(TEAMS_WEBHOOK_SECRET_NAME, TEAMS_WEBHOOK_SECRET_KEY_IMPORTANT_MESSAGES)
        webhook_url_unimportant = get_secret_by_name_and_key(TEAMS_WEBHOOK_SECRET_NAME, TEAMS_WEBHOOK_SECRET_KEY_UNIMPORTANT_MESSAGES)
        if 'UNIQUE_SHORT_NAME' not in os.environ:
            raise ValueError("Missing environment variable: UNIQUE_SHORT_NAME")
        log_source_name = os.environ.get('UNIQUE_SHORT_NAME', "")
        records: List[Dict[str, Any]] = event.get("Records", [])

        for record in records:
            if "Sns" not in record:
                logger.error(f"Record doesn't contain Sns: {record}")
                continue
            if "Message" not in record.get("Sns", {}):
                logger.error(f"Record doesn't contain Message: {record.get("Sns", {})}")
                continue
            raw_sns_message = record.get("Sns", {}).get("Message", {})
            if isinstance(raw_sns_message, str):
                raw_sns_message = json.loads(raw_sns_message)
            logger.info("Raw SNS message: %s", raw_sns_message)  # limit log size
            sns_message = parse_log_event_json_to_readable_message(raw_sns_message)
            logger.info("Readable SNS message: %s", sns_message[:500])  # limit log size
            if is_important_sns_message(raw_sns_message, log_source_name):
                send_to_teams(sns_message, webhook_url_important)
            else:
                send_to_teams(sns_message, webhook_url_unimportant)

        return {"statusCode": 200, "body": "Messages sent to Teams."}
    
    except Exception as e:
        logger.error("Unhandled error in lambda_handler: %s", e, exc_info=True)
        report_delivery_failure()
        return {"statusCode": 500, "body": "Failed to process SNS messages."}

def send_to_teams(message: str, webhook_url: str) -> None:
    """Send a simple text message to a Microsoft Teams channel."""
    # avoid showing full URLs as that might trigger teams to fetch the URLs
    url_replacements = {
        'https://staging.cell-a.openbraininstitute.org': 'STAGING.CELL-A',
        'https://cell-a.openbraininstitute.org': 'CELL-A',
        'https://staging.cell-b.openbraininstitute.org': 'STAGING.CELL-B',
        'https://cell-b.openbraininstitute.org': 'CELL-B',
        'https://staging.openbraininstitute.org': 'STAGING',
        'https://www.openbraininstitute.org': 'WWW',
        'http://staging.cell-a.openbraininstitute.org': 'STAGING.CELL-A',
        'http://cell-a.openbraininstitute.org': 'CELL-A',
        'http://staging.cell-b.openbraininstitute.org': 'STAGING.CELL-B',
        'http://cell-b.openbraininstitute.org': 'CELL-B',
        'http://staging.openbraininstitute.org': 'STAGING',
        'http://www.openbraininstitute.org': 'WWW',
    }
    for url, replacement in url_replacements.items():
        message = message.replace(url, replacement)
    headers = {'Content-Type': 'application/json'}
    teams_payload = {
        "type": "message",
        "attachments": [
            {
                "contentType": "application/vnd.microsoft.card.adaptive",
                "contentUrl": None,
                "content": {
                    "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
                    "type": "AdaptiveCard",
                    "version": "1.2",
                    "body": [
                        {
                            "type": "TextBlock",
                            "text": message,
                            "wrap": True
                        }
                    ]
                }
            }
        ]
    }

    req = urllib.request.Request(
        webhook_url,
        data=json.dumps(teams_payload).encode('utf-8'),
        headers=headers
    )
    try:
        with urllib.request.urlopen(req) as response:
            logger.info("Message sent to Teams, response code: %s", response.getcode())
    except Exception as e:
        logger.error("Failed to send message to Teams: %s", e, exc_info=True)
        logger.error("Failed payload: %s, webhook_url ends with: %s", teams_payload, webhook_url[-4:])
        raise
