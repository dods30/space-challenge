-- Agent Performance Metrics Calculation
-- Space Travel Agent Assignment Algorithm Supporting Queries

-- 1. CONVERSION RATE (assignments → confirmed bookings)
-- Calculate conversion rate by agent
WITH agent_conversions AS (
    SELECT 
        ah.AgentID,
        sta.FirstName,
        sta.LastName,
        sta.DepartmentName,
        COUNT(ah.AssignmentID) as total_assignments,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
        COUNT(CASE WHEN b.BookingStatus = 'Cancelled' THEN 1 END) as cancelled_bookings,
        COUNT(CASE WHEN b.BookingStatus = 'Pending' THEN 1 END) as pending_bookings,
        ROUND(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
            2
        ) as conversion_rate_percent
    FROM assignment_history ah
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
    GROUP BY ah.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName
)
SELECT * FROM agent_conversions
ORDER BY conversion_rate_percent DESC, total_assignments DESC;

-- 2. REVENUE GENERATION (total booking value)
-- Calculate total and average revenue by agent
WITH agent_revenue AS (
    SELECT 
        ah.AgentID,
        sta.FirstName,
        sta.LastName,
        sta.DepartmentName,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as total_revenue,
        AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END) as avg_revenue_per_booking,
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.PackageRevenue ELSE 0 END) as total_package_revenue,
        ROUND(
            SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.PackageRevenue ELSE 0 END) * 100.0 / 
            NULLIF(SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END), 0),
            2
        ) as package_upsell_rate
    FROM assignment_history ah
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
    GROUP BY ah.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName
)
SELECT * FROM agent_revenue
WHERE total_revenue > 0
ORDER BY total_revenue DESC;

-- 3. CUSTOMER SATISFACTION (agent ratings)
-- Agent ratings with performance context
SELECT 
    AgentID,
    FirstName,
    LastName,
    DepartmentName,
    AverageCustomerServiceRating,
    YearsOfService,
    JobTitle,
    CASE 
        WHEN AverageCustomerServiceRating >= 4.8 THEN 'Excellent'
        WHEN AverageCustomerServiceRating >= 4.5 THEN 'Very Good'
        WHEN AverageCustomerServiceRating >= 4.0 THEN 'Good'
        WHEN AverageCustomerServiceRating >= 3.5 THEN 'Fair'
        ELSE 'Needs Improvement'
    END as rating_category
FROM space_travel_agents
ORDER BY AverageCustomerServiceRating DESC, YearsOfService DESC;

-- 4. AGENT SPECIALIZATION (department/destination matching)
-- Calculate agent performance by destination and department
WITH destination_performance AS (
    SELECT 
        ah.AgentID,
        sta.FirstName,
        sta.LastName,
        sta.DepartmentName,
        b.Destination,
        COUNT(ah.AssignmentID) as assignments_to_destination,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_for_destination,
        ROUND(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
            2
        ) as destination_conversion_rate,
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as destination_revenue
    FROM assignment_history ah
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
    WHERE b.Destination IS NOT NULL
    GROUP BY ah.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName, b.Destination
    HAVING COUNT(ah.AssignmentID) >= 3  -- Only show destinations with 3+ assignments
)
SELECT * FROM destination_performance
ORDER BY AgentID, destination_conversion_rate DESC;

-- Department specialization summary
SELECT 
    sta.DepartmentName,
    b.Destination,
    COUNT(ah.AssignmentID) as total_assignments,
    COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
    ROUND(
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
        2
    ) as dept_destination_conversion_rate,
    SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as total_revenue
FROM assignment_history ah
LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
WHERE b.Destination IS NOT NULL
GROUP BY sta.DepartmentName, b.Destination
ORDER BY sta.DepartmentName, dept_destination_conversion_rate DESC;

-- 5. COMMUNICATION PREFERENCE ALIGNMENT
-- Agent performance by communication method
WITH comm_performance AS (
    SELECT 
        ah.AgentID,
        sta.FirstName,
        sta.LastName,
        ah.CommunicationMethod,
        COUNT(ah.AssignmentID) as assignments_by_comm_method,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_by_comm_method,
        ROUND(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
            2
        ) as comm_method_conversion_rate,
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as comm_method_revenue
    FROM assignment_history ah
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
    GROUP BY ah.AgentID, sta.FirstName, sta.LastName, ah.CommunicationMethod
    HAVING COUNT(ah.AssignmentID) >= 3  -- Only show comm methods with 3+ assignments
)
SELECT * FROM comm_performance
ORDER BY AgentID, comm_method_conversion_rate DESC;

-- Overall communication method effectiveness
SELECT 
    ah.CommunicationMethod,
    COUNT(ah.AssignmentID) as total_assignments,
    COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
    ROUND(
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
        2
    ) as overall_conversion_rate,
    SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as total_revenue,
    ROUND(
        AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END), 
        2
    ) as avg_revenue_per_booking
FROM assignment_history ah
LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
GROUP BY ah.CommunicationMethod
ORDER BY overall_conversion_rate DESC;

-- 6. LEAD SOURCE OPTIMIZATION
-- Agent performance by lead source
WITH lead_source_performance AS (
    SELECT 
        ah.AgentID,
        sta.FirstName,
        sta.LastName,
        ah.LeadSource,
        COUNT(ah.AssignmentID) as assignments_by_lead_source,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_by_lead_source,
        ROUND(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
            2
        ) as lead_source_conversion_rate,
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as lead_source_revenue
    FROM assignment_history ah
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
    GROUP BY ah.AgentID, sta.FirstName, sta.LastName, ah.LeadSource
    HAVING COUNT(ah.AssignmentID) >= 3  -- Only show lead sources with 3+ assignments
)
SELECT * FROM lead_source_performance
ORDER BY AgentID, lead_source_conversion_rate DESC;

-- Overall lead source effectiveness
SELECT 
    ah.LeadSource,
    COUNT(ah.AssignmentID) as total_assignments,
    COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
    ROUND(
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
        2
    ) as overall_conversion_rate,
    SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as total_revenue,
    ROUND(
        AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END), 
        2
    ) as avg_revenue_per_booking,
    ROUND(
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) / 
        COUNT(ah.AssignmentID), 
        2
    ) as revenue_per_assignment
FROM assignment_history ah
LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
GROUP BY ah.LeadSource
ORDER BY revenue_per_assignment DESC;

-- COMPREHENSIVE AGENT SCORING QUERY
-- This combines all metrics for the assignment algorithm
WITH agent_metrics AS (
    SELECT 
        ah.AgentID,
        sta.FirstName,
        sta.LastName,
        sta.DepartmentName,
        sta.AverageCustomerServiceRating,
        sta.YearsOfService,
        COUNT(ah.AssignmentID) as total_assignments,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
        ROUND(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / COUNT(ah.AssignmentID), 
            2
        ) as conversion_rate,
        SUM(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue ELSE 0 END) as total_revenue,
        ROUND(
            AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END), 
            2
        ) as avg_revenue_per_booking
    FROM assignment_history ah
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    LEFT JOIN space_travel_agents sta ON ah.AgentID = sta.AgentID
    GROUP BY ah.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName, 
             sta.AverageCustomerServiceRating, sta.YearsOfService
),
score_components AS (
    SELECT *,
        -- Normalize metrics to 0-100 scale for scoring
        ROUND((conversion_rate / 100.0) * 40, 2) as conversion_score,  -- 40% weight
        ROUND((AverageCustomerServiceRating / 5.0) * 25, 2) as satisfaction_score,  -- 25% weight
        ROUND((total_revenue / (SELECT MAX(total_revenue) FROM agent_metrics)) * 25, 2) as revenue_score,  -- 25% weight
        ROUND((YearsOfService / (SELECT MAX(YearsOfService) FROM agent_metrics)) * 10, 2) as experience_score  -- 10% weight
    FROM agent_metrics
    WHERE total_assignments >= 5  -- Only include agents with sufficient assignment history
)
SELECT *,
    ROUND(conversion_score + satisfaction_score + revenue_score + experience_score, 2) as total_score
FROM score_components
ORDER BY total_score DESC;
