using Microsoft.Data.SqlClient;

namespace AfetStok.Api.Data;

public interface ISqlConnectionFactory
{
    SqlConnection CreateConnection();
}

public sealed class SqlConnectionFactory(IConfiguration configuration) : ISqlConnectionFactory
{
    private readonly string _connectionString =
        configuration.GetConnectionString("DefaultConnection")
        ?? throw new InvalidOperationException("ConnectionStrings:DefaultConnection bulunamadı.");

    public SqlConnection CreateConnection() => new(_connectionString);
}
