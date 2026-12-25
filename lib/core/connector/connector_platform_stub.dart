import 'connector_platform.dart';

/// Phones have the Connector app instead; MONMan itself stays offline.
ConnectorPlatform? createConnectorPlatform(String authUrl, String anonKey) =>
    null;
