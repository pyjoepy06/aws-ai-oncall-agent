import os
import base64
from urllib.parse import parse_qs
import boto3
from twilio.request_validator import RequestValidator
from twilio.twiml.voice_response import VoiceResponse

def handler(event, context):
    body = event.get("body") or ""
    if event.get("isBase64Encoded"):
        body = base64.b64decode(body).decode()
    params = {k: v[0] for k, v in parse_qs(body, keep_blank_values=True).items()}
    headers = {k.lower(): v for k, v in event.get("headers", {}).items()}
    token = boto3.client("secretsmanager").get_secret_value(
        SecretId=os.environ["SECRET_ARN"])["SecretString"]
    if not RequestValidator(token).validate(
        os.environ["VOICE_URL"], params, headers.get("x-twilio-signature", "")
    ):
        return {"statusCode": 403, "body": "Forbidden"}
    boto3.client("sns").publish(
        TopicArn=os.environ["TOPIC_ARN"],
        Subject="On-call notification received",
        Message="Incoming call received by automated assistant. Human acknowledgment required. Call SID: " + params.get("CallSid", "unknown"))
    response = VoiceResponse()
    response.pause(length=5)
    response.play(digits="1")
    response.pause(length=10)
    response.say("This is Joel Gray's automated on-call assistant. A notification has been sent. Human acknowledgment is still required.")
    response.pause(length=5)
    response.hangup()
    return {"statusCode": 200, "headers": {"Content-Type": "application/xml"}, "body": str(response)}
